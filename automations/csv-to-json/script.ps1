<#
.SYNOPSIS
    Converts a CSV file to JSON, with optional column filtering.
.DESCRIPTION
    Reads the CSV with Import-Csv and always returns a JSON array, even for one row
    or none. Values are trimmed and empty cells become null. With -Column only those
    columns are kept, in the order given.
.PARAMETER Path
    The CSV file to read.
.PARAMETER Column
    Columns to keep, in this order. Names are matched without case. Default: all.
.PARAMETER Delimiter
    The character between fields. Default: comma.
.PARAMETER OutFile
    Write the JSON to this file (UTF-8) instead of printing it.
.PARAMETER Compress
    Write the JSON on one line.
.EXAMPLE
    ./script.ps1 -Path servers.csv -Column Name, Address
.EXAMPLE
    ./script.ps1 -Path export.csv -Delimiter ';' -OutFile export.json -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$Path,

    [ValidateNotNullOrEmpty()]
    [string[]]$Column,

    [char]$Delimiter = ',',

    [string]$OutFile,

    [switch]$Compress
)

function Convert-CsvToJson {
    <#
    .SYNOPSIS
        Returns the rows of a CSV file as a JSON array string.
    .PARAMETER Path
        The CSV file to read.
    .PARAMETER Column
        Columns to keep, in this order, matched without case. Default: all.
    .PARAMETER Delimiter
        The character between fields.
    .PARAMETER Compress
        Return the JSON on one line.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [string[]]$Column,

        [char]$Delimiter = ',',

        [switch]$Compress
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "CSV file not found: $Path"
    }

    $rows = @(Import-Csv -LiteralPath $Path -Delimiter $Delimiter)

    # Import-Csv returns no rows for a file with only a header, so read the
    # first line in that case to still know the column names.
    $header = if ($rows.Count -gt 0) {
        $rows[0].PSObject.Properties.Name
    }
    else {
        (Get-Content -LiteralPath $Path -TotalCount 1) -split [regex]::Escape($Delimiter) |
            ForEach-Object { $_.Trim().Trim('"') }
    }

    # -eq on strings ignores case, so 'name' finds the column 'Name'.
    $selected = if ($Column) {
        foreach ($name in $Column) {
            $match = $header | Where-Object { $_ -eq $name } | Select-Object -First 1
            if (-not $match) {
                throw "Unknown column '$name'. Columns in the file: $($header -join ', ')"
            }
            $match
        }
    }
    else {
        $header
    }

    # One calculated property per column: same name, trimmed value, null when empty.
    # GetNewClosure keeps the value of $name that each script block was built with.
    # [string] unwraps the name: Select-Object rejects a wrapped PSObject as a Name.
    $properties = foreach ($name in $selected) {
        @{
            Name       = [string]$name
            Expression = {
                $value = "$($_.$name)".Trim()
                if ($value) { $value } else { $null }
            }.GetNewClosure()
        }
    }

    # -InputObject with @() keeps the array, even with zero or one row.
    $objects = @($rows | Select-Object -Property $properties)
    ConvertTo-Json -InputObject $objects -Depth 2 -Compress:$Compress
}

# Dot-sourcing (as the tests do) only loads the functions.
if ($MyInvocation.InvocationName -ne '.') {
    $json = Convert-CsvToJson -Path $Path -Column $Column -Delimiter $Delimiter -Compress:$Compress

    if (-not $OutFile) {
        $json
    }
    elseif ($PSCmdlet.ShouldProcess($OutFile, 'Write JSON file')) {
        Set-Content -LiteralPath $OutFile -Value $json -Encoding utf8 -Confirm:$false
    }
}
