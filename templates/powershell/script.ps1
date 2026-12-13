<#
.SYNOPSIS
    Prints a greeting.
.EXAMPLE
    ./script.ps1 -Name 'example'
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Name = '__SLUG__'
)

function Get-Greeting {
    <#
    .SYNOPSIS
        Returns a greeting for a name.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    "Hello from $Name"
}

# Dot-sourcing (as the tests do) only loads the functions.
if ($MyInvocation.InvocationName -ne '.') {
    Get-Greeting -Name $Name
}
