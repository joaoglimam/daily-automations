<#
.SYNOPSIS
    Lists local drives whose free space is below a threshold.
.DESCRIPTION
    Reads the local fixed disks through CIM and returns one object per drive that is
    running out of space, fullest first. It only reads information and changes nothing.
.PARAMETER ThresholdPercent
    Report drives with less free space than this percentage (1 to 100). Default: 15.
.EXAMPLE
    ./script.ps1
.EXAMPLE
    ./script.ps1 -ThresholdPercent 25 | Export-Csv low-disks.csv
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 100)]
    [int]$ThresholdPercent = 15
)

function Get-DiskSpaceReport {
    <#
    .SYNOPSIS
        Returns the local fixed drives with less free space than the threshold.
    .PARAMETER ThresholdPercent
        Free space percentage (1 to 100) under which a drive is reported.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [ValidateRange(1, 100)]
        [int]$ThresholdPercent = 15
    )

    # DriveType 3 = local fixed disk (no USB sticks, network shares or DVDs).
    Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType = 3' |
        # Locked or unformatted volumes report no size; skip them to avoid dividing by zero.
        Where-Object { $_.Size -gt 0 } |
        Where-Object { $_.FreeSpace / $_.Size * 100 -lt $ThresholdPercent } |
        Sort-Object { $_.FreeSpace / $_.Size } |
        ForEach-Object {
            [pscustomobject]@{
                Drive       = $_.DeviceID
                SizeGB      = [math]::Round($_.Size / 1GB, 1)
                FreeGB      = [math]::Round($_.FreeSpace / 1GB, 1)
                FreePercent = [math]::Round($_.FreeSpace / $_.Size * 100, 1)
            }
        }
}

# Dot-sourcing (as the tests do) only loads the function.
if ($MyInvocation.InvocationName -ne '.') {
    Get-DiskSpaceReport -ThresholdPercent $ThresholdPercent
}
