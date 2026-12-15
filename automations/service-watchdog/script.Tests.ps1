BeforeAll {
    # -Name is mandatory, and without a value PowerShell would stop and ask for one.
    . $PSScriptRoot/script.ps1 -Name 'NotUsed'
}

Describe 'Service watchdog' {
    BeforeEach {
        # Fake services, so no test reads or changes a real one.
        $services = @{
            ExampleWeb      = @{ Status = 'Running'; StartType = 'Automatic' }
            ExampleQueue    = @{ Status = 'Stopped'; StartType = 'Automatic' }
            ExampleCache    = @{ Status = 'Stopped'; StartType = 'Manual' }
            ExampleDisabled = @{ Status = 'Stopped'; StartType = 'Disabled' }
            ExamplePaused   = @{ Status = 'Paused'; StartType = 'Automatic' }
        }
        Mock Get-Service {
            $service = $services["$Name"]
            if (-not $service) { throw "Cannot find any service with service name '$Name'." }
            [pscustomobject]@{ Name = "$Name"; Status = $service.Status; StartType = $service.StartType }
        }
        Mock Start-Service { $services["$Name"].Status = 'Running' }
    }

    Describe 'Invoke-ServiceWatchdog' {
        It 'leaves a running service alone' {
            (Invoke-ServiceWatchdog -Name 'ExampleWeb').Result | Should -Be 'Running'
            Should -Invoke Start-Service -Times 0 -Exactly
        }

        It 'starts a stopped service' {
            (Invoke-ServiceWatchdog -Name 'ExampleQueue').Result | Should -Be 'Started'
            Should -Invoke Start-Service -Times 1 -Exactly -ParameterFilter { $Name -eq 'ExampleQueue' }
        }

        It 'changes nothing with -WhatIf' {
            $report = Invoke-ServiceWatchdog -Name 'ExampleQueue' -WhatIf
            $report.Result | Should -Be 'Skipped'
            Should -Invoke Start-Service -Times 0 -Exactly
        }

        It 'does not start a disabled service' {
            $report = Invoke-ServiceWatchdog -Name 'ExampleDisabled'
            $report.Result | Should -Be 'Skipped'
            $report.Detail | Should -BeLike '*Disabled*'
            Should -Invoke Start-Service -Times 0 -Exactly
        }

        It 'reports a service in another state without changing it' {
            $report = Invoke-ServiceWatchdog -Name 'ExamplePaused'
            $report.Result | Should -Be 'Skipped'
            $report.Detail | Should -BeLike '*Paused*'
            Should -Invoke Start-Service -Times 0 -Exactly
        }

        It 'continues with the next service after an error' {
            Mock Start-Service { throw 'Access is denied.' } -ParameterFilter { $Name -eq 'ExampleQueue' }
            $report = Invoke-ServiceWatchdog -Name 'ExampleMissing', 'ExampleQueue', 'ExampleCache'
            $report.Result | Should -Be 'Failed', 'Failed', 'Started'
            $report[0].Detail | Should -BeLike '*Cannot find*'
            $report[1].Detail | Should -Be 'Access is denied.'
        }

        It 'reports a service that stops again right after the start' {
            Mock Start-Service { }
            (Invoke-ServiceWatchdog -Name 'ExampleQueue').Result | Should -Be 'Failed'
        }

        It 'accepts names from the pipeline' {
            ('ExampleWeb', 'ExampleQueue' | Invoke-ServiceWatchdog).Result | Should -Be 'Running', 'Started'
        }

        It 'rejects the name "<_>"' -ForEach '*', 'Example?', '' {
            { Invoke-ServiceWatchdog -Name $_ } | Should -Throw '*Name*'
            Should -Invoke Start-Service -Times 0 -Exactly
        }
    }

    Describe 'script.ps1' {
        It 'exits with 0 when every service is running at the end' {
            $report = & $PSScriptRoot/script.ps1 -Name 'ExampleWeb', 'ExampleQueue'
            $report.Result | Should -Be 'Running', 'Started'
            $LASTEXITCODE | Should -Be 0
        }

        It 'exits with 1 when a service is still down' {
            $report = & $PSScriptRoot/script.ps1 -Name 'ExampleWeb', 'ExampleMissing'
            $report.Result | Should -Be 'Running', 'Failed'
            $LASTEXITCODE | Should -Be 1
        }

        It 'passes -WhatIf to the function' {
            $report = & $PSScriptRoot/script.ps1 -Name 'ExampleQueue' -WhatIf
            $report.Result | Should -Be 'Skipped'
            $LASTEXITCODE | Should -Be 1
            Should -Invoke Start-Service -Times 0 -Exactly
        }
    }
}
