<#
.SYNOPSIS
    Checks a list of Windows services and starts the ones that are stopped.
.DESCRIPTION
    Returns one object per service. Disabled services and services in any other state
    (for example Paused) are reported but not changed. The exit code is 0 when every
    service is running at the end and 1 when at least one is not.
.PARAMETER Name
    One or more service names. Wildcards are not accepted, so the script never starts
    a service that was not listed.
.EXAMPLE
    ./script.ps1 -Name Spooler, W32Time -WhatIf
.EXAMPLE
    ./script.ps1 -Name Spooler | ConvertTo-Json
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[^*?\[\]]+$')]
    [string[]]$Name
)

function Invoke-ServiceWatchdog {
    <#
    .SYNOPSIS
        Starts the stopped services in a list and reports the result for each one.
    .PARAMETER Name
        One or more service names, without wildcards.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [ValidatePattern('^[^*?\[\]]+$')]
        [string[]]$Name
    )

    process {
        foreach ($serviceName in $Name) {
            $result = 'Skipped'
            $detail = ''

            # The try is inside the loop: one broken service must not stop the others.
            try {
                $service = Get-Service -Name $serviceName -ErrorAction Stop

                if ($service.Status -eq 'Running') {
                    $result = 'Running'
                }
                elseif ($service.Status -ne 'Stopped') {
                    $detail = "Status is $($service.Status)"
                }
                elseif ($service.StartType -eq 'Disabled') {
                    $detail = 'Startup type is Disabled'
                }
                elseif ($PSCmdlet.ShouldProcess($serviceName, 'Start service')) {
                    # ShouldProcess already asked, so Start-Service must not ask again.
                    Start-Service -Name $serviceName -Confirm:$false -ErrorAction Stop

                    # Some services start and stop again at once, so check the new status.
                    $status = (Get-Service -Name $serviceName -ErrorAction Stop).Status
                    if ($status -ne 'Running') {
                        throw "Status is $status after the start"
                    }
                    $result = 'Started'
                }
                else {
                    $detail = 'Stopped, start not confirmed'
                }
            }
            catch {
                $result = 'Failed'
                $detail = $_.Exception.Message
            }

            [pscustomobject]@{
                Name   = $serviceName
                Result = $result
                Detail = $detail
            }
        }
    }
}

# Dot-sourcing (as the tests do) only loads the function.
if ($MyInvocation.InvocationName -ne '.') {
    # -WhatIf and -Confirm reach the function through the preference variables.
    $report = @(Invoke-ServiceWatchdog -Name $Name)
    $report
    exit [int]($report.Result -contains 'Skipped' -or $report.Result -contains 'Failed')
}
