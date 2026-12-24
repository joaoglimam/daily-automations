<#
.SYNOPSIS
    Scans files for text that looks like a secret: cloud keys, tokens, private keys and passwords.
.DESCRIPTION
    Returns one object per finding: Path, Line, Rule and Match. Match shows only the first
    four characters of the secret, so the report itself never leaks it. Folders such as
    .git and node_modules, binary files and files over -MaxSizeKB are skipped. A line that
    contains "secret-scanner: ignore" is skipped too, for documented false positives.
    The exit code is 1 when anything was found, so the script can block a commit or a build.
.PARAMETER Path
    A folder (scanned recursively) or a single file.
.PARAMETER MaxSizeKB
    Larger files are skipped. Default: 1024.
.EXAMPLE
    ./script.ps1 -Path . | Format-Table
.EXAMPLE
    ./script.ps1 -Path ./deploy | Export-Csv findings.csv
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Path,

    [ValidateRange(1, 102400)]
    [int]$MaxSizeKB = 1024
)

# Each pattern names the secret part (?<value>...), which is the part that gets masked.
$script:Rules = [ordered]@{
    'AWS access key'            = '\b(?<value>(?:AKIA|ASIA)[0-9A-Z]{16})\b'
    'GitHub token'              = '\b(?<value>gh[pousr]_[A-Za-z0-9]{36,})\b'
    'Slack token'               = '\b(?<value>xox[abprs]-[A-Za-z0-9-]{10,})'
    'Private key'               = '(?<value>-----BEGIN (?:RSA |EC |DSA |OPENSSH |ENCRYPTED )?PRIVATE KEY-----)'
    'Password in URL'           = '\b[a-z][a-z0-9+.-]*://[^\s:/@]+:(?<value>[^\s@/]{3,})@'
    # password = "...", api_key: ..., token=...: at least 8 characters that are a literal value.
    # Skipped: variables and environment reads ($VAR, ${VAR}, $env:X, process.env.X, os.environ,
    # %VAR%), placeholders (<your-token>, changeme, xxxxxxxx) and values marked test-only.
    'Generic secret assignment' = '(?i)\b(?:password|passwd|pwd|secret|api[_-]?key|access[_-]?key|token)\b["'']?\s*[:=]\s*["'']?(?!\$|%|<|process\.env\.|os\.environ|(?:changeme|example|placeholder|x{4,})\b|[^\s"'']*test-only)(?<value>[^\s"''<>]{8,})'
}
$script:SkippedFolders = '.git', 'node_modules', '.terraform', '.venv', '__pycache__'

function Test-BinaryFile {
    <#
    .SYNOPSIS
        True when the first bytes of a file contain a NUL byte, as images and archives do.
    .PARAMETER File
        The file to check.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)][IO.FileInfo]$File)

    $stream = [IO.File]::OpenRead($File.FullName)
    try {
        $buffer = [byte[]]::new([Math]::Min(8000, $File.Length))
        $read = $stream.Read($buffer, 0, $buffer.Length)
        return $read -gt 0 -and [Array]::IndexOf($buffer, [byte]0, 0, $read) -ge 0
    }
    finally {
        $stream.Dispose()
    }
}

function Get-ScanFile {
    <#
    .SYNOPSIS
        Lists the text files to scan under a folder, or the file itself.
    .PARAMETER Path
        A folder or a file.
    .PARAMETER MaxSizeKB
        Larger files are skipped.
    #>
    [CmdletBinding()]
    [OutputType([IO.FileInfo])]
    param([Parameter(Mandatory)][string]$Path, [int]$MaxSizeKB = 1024)

    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    $files = if ($item.PSIsContainer) { Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Force } else { $item }

    foreach ($file in $files) {
        $relative = [IO.Path]::GetRelativePath($item.FullName, $file.FullName)
        $folders = $relative -split '[\\/]' | Select-Object -SkipLast 1
        if ($folders | Where-Object { $_ -in $script:SkippedFolders }) { continue }
        if ($file.Length -eq 0 -or $file.Length -gt $MaxSizeKB * 1KB) { continue }
        if (Test-BinaryFile -File $file) { continue }
        $file
    }
}

function Find-Secret {
    <#
    .SYNOPSIS
        Scans a folder or file and returns the secret-like findings, masked.
    .PARAMETER Path
        A folder (recursive) or a single file.
    .PARAMETER MaxSizeKB
        Larger files are skipped.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param([Parameter(Mandatory)][string]$Path, [int]$MaxSizeKB = 1024)

    $root = (Get-Item -LiteralPath $Path -Force -ErrorAction Stop).FullName
    $files = @(Get-ScanFile -Path $Path -MaxSizeKB $MaxSizeKB)
    if ($files.Count -eq 0) { return }

    foreach ($rule in $script:Rules.GetEnumerator()) {
        # Select-String reads every file once per rule and reports the line number.
        foreach ($hit in Select-String -LiteralPath $files.FullName -Pattern $rule.Value -AllMatches -CaseSensitive) {
            if ($hit.Line -match 'secret-scanner:\s*ignore') { continue }
            foreach ($match in $hit.Matches) {
                $value = $match.Groups['value'].Value
                [pscustomobject]@{
                    Path  = if ($hit.Path -eq $root) { $hit.Path } else { [IO.Path]::GetRelativePath($root, $hit.Path) }
                    Line  = $hit.LineNumber
                    Rule  = $rule.Key
                    Match = $value.Substring(0, [Math]::Min(4, $value.Length)) + '****'
                }
            }
        }
    }
}

# Dot-sourcing (as the tests do) only loads the functions.
if ($MyInvocation.InvocationName -ne '.') {
    $findings = @(Find-Secret -Path $Path -MaxSizeKB $MaxSizeKB | Sort-Object Path, Line)
    $findings
    if ($findings.Count -gt 0) {
        Write-Warning "$($findings.Count) possible secret(s) found. Remove them, rotate them, and use a secret store."
    }
    exit [int]($findings.Count -gt 0)
}
