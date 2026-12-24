# The analyzer cannot see that Pester runs BeforeEach and It in the same scope.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Variables set in BeforeEach are used in It blocks.')]
param()

BeforeAll {
    # -Path is mandatory, and without a value PowerShell would stop and ask for one.
    . $PSScriptRoot/script.ps1 -Path 'NotUsed'

    # Fake definition and fake existing task, test-only values.
    function Get-Definition {
        [pscustomobject]@{
            name        = 'ExampleReport'
            path        = '\Example\'
            description = 'Example report'
            action      = [pscustomobject]@{ execute = 'pwsh.exe'; arguments = '-File C:\Example\report.ps1'; workingDirectory = 'C:\Example' }
            trigger     = [pscustomobject]@{ type = 'Daily'; at = '06:30' }
            enabled     = $true
        }
    }

    # The same task as Get-ScheduledTask would return it, with only the properties the script reads.
    function Get-ExistingTask {
        [pscustomobject]@{
            TaskName    = 'ExampleReport'
            TaskPath    = '\Example\'
            Description = 'Example report'
            Actions     = @([pscustomobject]@{ Execute = 'pwsh.exe'; Arguments = '-File C:\Example\report.ps1'; WorkingDirectory = 'C:\Example' })
            Triggers    = @([pscustomobject]@{
                    CimClass      = [pscustomobject]@{ CimClassName = 'MSFT_TaskDailyTrigger' }
                    StartBoundary = '2026-12-24T06:30:00-03:00'
                    DaysOfWeek    = $null
                })
            Settings    = [pscustomobject]@{ Enabled = $true }
        }
    }
}

Describe 'Read-TaskDefinition' {
    It 'reads one object or a list from the JSON file' {
        @(Read-TaskDefinition -Path "$PSScriptRoot/tasks.json").name | Should -Be 'DailyDiskReport', 'WeeklyLogCleanup'

        Get-Definition | ConvertTo-Json -Depth 5 | Set-Content "$TestDrive/one.json"
        @(Read-TaskDefinition -Path "$TestDrive/one.json").Count | Should -Be 1
    }

    It 'rejects a definition without the required fields' {
        '{ "name": "NoAction", "trigger": { "type": "Daily", "at": "06:30" } }' | Set-Content "$TestDrive/bad.json"
        { Read-TaskDefinition -Path "$TestDrive/bad.json" } | Should -Throw '*NoAction*action.execute*'
    }

    It 'rejects an unknown trigger type and a bad time' {
        '{ "name": "X", "action": { "execute": "a.exe" }, "trigger": { "type": "Hourly", "at": "06:30" } }' | Set-Content "$TestDrive/type.json"
        { Read-TaskDefinition -Path "$TestDrive/type.json" } | Should -Throw '*Daily, Weekly or AtStartup*'
        '{ "name": "X", "action": { "execute": "a.exe" }, "trigger": { "type": "Daily", "at": "6h30" } }' | Set-Content "$TestDrive/time.json"
        { Read-TaskDefinition -Path "$TestDrive/time.json" } | Should -Throw '*HH:mm*'
    }
}

Describe 'Get-TaskDifference' {
    It 'finds nothing when the task matches the definition' {
        Get-TaskDifference -Definition (Get-Definition) -Existing (Get-ExistingTask) | Should -BeNullOrEmpty
    }

    It 'names every field that changed' {
        $existing = Get-ExistingTask
        $existing.Actions[0].Arguments = '-File C:\Example\old.ps1'
        $existing.Triggers[0].StartBoundary = '2026-12-24T07:00:00'
        $existing.Settings.Enabled = $false

        Get-TaskDifference -Definition (Get-Definition) -Existing $existing | Should -Be 'action.arguments', 'trigger', 'enabled'
    }

    It 'compares the days of a weekly trigger' {
        $definition = Get-Definition
        $definition.trigger = [pscustomobject]@{ type = 'Weekly'; at = '06:30'; daysOfWeek = @('Saturday', 'Sunday') }
        $existing = Get-ExistingTask
        $existing.Triggers[0].CimClass.CimClassName = 'MSFT_TaskWeeklyTrigger'
        $existing.Triggers[0].DaysOfWeek = 65  # Sunday (1) + Saturday (64)

        Get-TaskDifference -Definition $definition -Existing $existing | Should -BeNullOrEmpty
        $existing.Triggers[0].DaysOfWeek = 64
        Get-TaskDifference -Definition $definition -Existing $existing | Should -Be 'trigger'
    }
}

Describe 'Sync-ScheduledTaskDefinition' {
    BeforeEach {
        Mock Register-ScheduledTask { }
    }

    It 'creates a task that does not exist' {
        Mock Get-ScheduledTask { }
        $result = Get-Definition | Sync-ScheduledTaskDefinition
        $result.Result | Should -Be 'Created'
        Should -Invoke Register-ScheduledTask -Times 1 -Exactly -ParameterFilter {
            $TaskName -eq 'ExampleReport' -and $TaskPath -eq '\Example\' -and $Force -and
            $Action[0].Execute -eq 'pwsh.exe' -and $Trigger[0].CimClass.CimClassName -eq 'MSFT_TaskDailyTrigger'
        }
    }

    It 'leaves a matching task alone (idempotent)' {
        Mock Get-ScheduledTask { Get-ExistingTask }
        $result = Get-Definition | Sync-ScheduledTaskDefinition
        $result.Result | Should -Be 'Unchanged'
        Should -Invoke Register-ScheduledTask -Times 0 -Exactly
    }

    It 'updates a task that drifted and lists the changes' {
        Mock Get-ScheduledTask { $task = Get-ExistingTask; $task.Description = 'Old text'; $task }
        $result = Get-Definition | Sync-ScheduledTaskDefinition
        $result.Result | Should -Be 'Updated'
        $result.Changes | Should -Be 'description'
        Should -Invoke Register-ScheduledTask -Times 1 -Exactly
    }

    It 'registers a disabled task with disabled settings' {
        Mock Get-ScheduledTask { }
        $definition = Get-Definition
        $definition.enabled = $false
        $null = $definition | Sync-ScheduledTaskDefinition
        Should -Invoke Register-ScheduledTask -ParameterFilter { -not $Settings.Enabled }
    }

    It 'changes nothing with -WhatIf' {
        Mock Get-ScheduledTask { }
        $result = Get-Definition | Sync-ScheduledTaskDefinition -WhatIf
        $result.Result | Should -Be 'Skipped'
        Should -Invoke Register-ScheduledTask -Times 0 -Exactly
    }

    It 'reports a failure and continues with the next task' {
        Mock Get-ScheduledTask { }
        Mock Register-ScheduledTask { throw 'Access is denied.' } -ParameterFilter { $TaskName -eq 'First' }
        $first = Get-Definition; $first.name = 'First'
        $second = Get-Definition; $second.name = 'Second'

        $results = $first, $second | Sync-ScheduledTaskDefinition
        $results.Result | Should -Be 'Failed', 'Created'
        $results[0].Changes | Should -Be 'Access is denied.'
    }
}
