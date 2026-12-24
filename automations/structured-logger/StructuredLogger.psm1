# Lower numbers are more detailed. -MinimumLevel drops every entry below it.
$script:LevelRank = @{ Debug = 0; Info = 1; Warning = 2; Error = 3 }

function Write-StructuredLog {
    <#
    .SYNOPSIS
        Appends one log entry as a JSON line, rotating the file when it gets too big.
    .DESCRIPTION
        Each entry is one line of compact JSON with timestamp (UTC, ISO 8601), level and
        message, followed by any extra fields from -Data. Tools such as jq, Loki or
        Elasticsearch can read the file without a custom parser.
        Before writing, if the entry would make the file bigger than -MaxSizeKB, the file
        is renamed to <name>.1, older files move up one number and the oldest one beyond
        -MaxFiles is deleted.
        Logging is not the change a -WhatIf is about, so entries are written even when the
        caller runs with -WhatIf.
    .PARAMETER Message
        The text of the entry.
    .PARAMETER Level
        Debug, Info (default), Warning or Error.
    .PARAMETER Path
        The log file. Set it once with $PSDefaultParameterValues['Write-StructuredLog:Path'].
    .PARAMETER Data
        Extra fields for the entry, for example @{ status = 200 }.
    .PARAMETER MinimumLevel
        Entries below this level are skipped. Default: Info.
    .PARAMETER MaxSizeKB
        Size limit of the current file before it is rotated. Default: 1024 (1 MB).
    .PARAMETER MaxFiles
        How many rotated files to keep. Default: 5.
    .PARAMETER PassThru
        Return the entry as an object.
    .EXAMPLE
        $PSDefaultParameterValues['Write-StructuredLog:Path'] = './logs/deploy.log'
        Write-StructuredLog 'Deploy started' -Data @{ version = '1.4.2' }
    .EXAMPLE
        Write-StructuredLog -Path ./app.log -Message 'Disk almost full' -Level Warning -Data @{ drive = 'D:' }
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [ValidateSet('Debug', 'Info', 'Warning', 'Error')]
        [string]$Level = 'Info',

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [System.Collections.IDictionary]$Data = @{},

        [ValidateSet('Debug', 'Info', 'Warning', 'Error')]
        [string]$MinimumLevel = 'Info',

        [ValidateRange(1, 1048576)]
        [int]$MaxSizeKB = 1024,

        [ValidateRange(1, 100)]
        [int]$MaxFiles = 5,

        [switch]$PassThru
    )

    if ($script:LevelRank[$Level] -lt $script:LevelRank[$MinimumLevel]) {
        return
    }

    $entry = [ordered]@{
        timestamp = (Get-Date).ToUniversalTime().ToString('o')
        level     = $Level.ToUpperInvariant()
        message   = $Message
    }
    foreach ($key in $Data.Keys) {
        if ($entry.Contains("$key")) {
            throw "The field '$key' is reserved and cannot be set with -Data."
        }
        $entry["$key"] = $Data[$key]
    }
    $line = $entry | ConvertTo-Json -Compress -Depth 5

    $folder = Split-Path -Path $Path -Parent
    if ($folder -and -not (Test-Path -LiteralPath $folder)) {
        $null = New-Item -ItemType Directory -Path $folder -Force -WhatIf:$false
    }

    # Rotate before writing, so the current file never passes the limit.
    $file = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    $lineBytes = [Text.Encoding]::UTF8.GetByteCount($line) + [Environment]::NewLine.Length
    if ($file -and $file.Length -gt 0 -and ($file.Length + $lineBytes) -gt ($MaxSizeKB * 1KB)) {
        # app.log.4 -> app.log.5, ... app.log.1 -> app.log.2; -Force replaces the oldest.
        for ($number = $MaxFiles - 1; $number -ge 1; $number--) {
            if (Test-Path -LiteralPath "$Path.$number") {
                Move-Item -LiteralPath "$Path.$number" -Destination "$Path.$($number + 1)" -Force -WhatIf:$false
            }
        }
        Move-Item -LiteralPath $Path -Destination "$Path.1" -Force -WhatIf:$false
    }

    Add-Content -LiteralPath $Path -Value $line -Encoding utf8 -WhatIf:$false

    if ($PassThru) {
        [pscustomobject]$entry
    }
}

Export-ModuleMember -Function Write-StructuredLog
