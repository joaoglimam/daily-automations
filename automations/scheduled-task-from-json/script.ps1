<#
.SYNOPSIS
    Creates or updates Windows scheduled tasks from a JSON file, and changes nothing when they already match.
.DESCRIPTION
    The JSON file holds one task definition or a list of them. For each one the script reads
    the existing task, compares description, action, trigger and enabled state, and registers
    the task only when it is missing or different. Run it as often as you like: a second run
    reports Unchanged. Returns one object per task: Name, Result (Created, Updated, Unchanged,
    Skipped or Failed) and Changes. The exit code is 1 when at least one task failed.
    Tasks run as the user who registers them. Registering under another path or for all users
    may need an elevated session.
.PARAMETER Path
    The JSON file with the task definitions.
.EXAMPLE
    ./script.ps1 -Path ./tasks.json -WhatIf
.EXAMPLE
    ./script.ps1 -Path ./tasks.json | Format-Table
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$Path
)

# Task Scheduler stores the weekdays of a weekly trigger as bits: Sunday = 1 ... Saturday = 64.
$script:DayBits = [ordered]@{ Sunday = 1; Monday = 2; Tuesday = 4; Wednesday = 8; Thursday = 16; Friday = 32; Saturday = 64 }
$script:TriggerClass = @{ MSFT_TaskDailyTrigger = 'Daily'; MSFT_TaskWeeklyTrigger = 'Weekly'; MSFT_TaskBootTrigger = 'AtStartup' }

function Read-TaskDefinition {
    <#
    .SYNOPSIS
        Reads and checks the task definitions in a JSON file.
    .PARAMETER Path
        The JSON file: one object or a list of objects.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param([Parameter(Mandatory)][string]$Path)

    foreach ($definition in @(Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json)) {
        $name = $definition.name
        if (-not $name -or $name -match '[\\/]') { throw "Every task needs a name without \ or /." }
        if (-not $definition.action.execute) { throw "${name}: action.execute is required." }
        if ($definition.trigger.type -notin 'Daily', 'Weekly', 'AtStartup') {
            throw "${name}: trigger.type must be Daily, Weekly or AtStartup."
        }
        if ($definition.trigger.type -ne 'AtStartup' -and $definition.trigger.at -notmatch '^([01]\d|2[0-3]):[0-5]\d$') {
            throw "${name}: trigger.at must be a time in HH:mm format, for example 06:30."
        }
        if ($definition.trigger.type -eq 'Weekly') {
            $days = @($definition.trigger.daysOfWeek)
            if ($days.Count -eq 0 -or ($days | Where-Object { $_ -notin $script:DayBits.Keys })) {
                throw "${name}: trigger.daysOfWeek must list days such as Monday or Sunday."
            }
        }
        $taskPath = if ($definition.path) { $definition.path } else { '\' }
        if ($taskPath -notmatch '^\\(.+\\)?$') { throw "${name}: path must start and end with \, for example \Ops\." }

        # Fill in the defaults, so later code reads every field the same way.
        [pscustomobject]@{
            name        = $name
            path        = $taskPath
            description = "$($definition.description)"
            action      = [pscustomobject]@{
                execute          = $definition.action.execute
                arguments        = "$($definition.action.arguments)"
                workingDirectory = "$($definition.action.workingDirectory)"
            }
            trigger     = $definition.trigger
            enabled     = $definition.enabled -ne $false
        }
    }
}

function Get-TriggerKey {
    <#
    .SYNOPSIS
        Describes a trigger as text (Daily@06:30, Weekly@23:00/65, AtStartup), so two can be compared.
    .PARAMETER Type
        Daily, Weekly or AtStartup.
    .PARAMETER At
        The start time as HH:mm.
    .PARAMETER DayMask
        The weekdays of a weekly trigger as bits.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([string]$Type, [string]$At, [int]$DayMask)

    switch ($Type) {
        'AtStartup' { 'AtStartup' }
        'Weekly' { "Weekly@$At/$DayMask" }
        default { "$Type@$At" }
    }
}

function Get-TaskDifference {
    <#
    .SYNOPSIS
        Lists the fields where an existing task differs from its definition.
    .PARAMETER Definition
        A definition from Read-TaskDefinition.
    .PARAMETER Existing
        The task from Get-ScheduledTask.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][pscustomobject]$Definition,
        [Parameter(Mandatory)][object]$Existing
    )

    $action = @($Existing.Actions)[0]
    $trigger = @($Existing.Triggers)[0]

    $wanted = $Definition.trigger
    $wantedMask = 0
    foreach ($day in @($wanted.daysOfWeek)) { if ($day) { $wantedMask += $script:DayBits[$day] } }
    $wantedKey = Get-TriggerKey -Type $wanted.type -At $wanted.at -DayMask $wantedMask

    $currentType = $script:TriggerClass["$($trigger.CimClass.CimClassName)"]
    $currentAt = if ("$($trigger.StartBoundary)" -match 'T(\d{2}:\d{2})') { $Matches[1] } else { '' }
    $currentKey = Get-TriggerKey -Type $currentType -At $currentAt -DayMask ([int]$trigger.DaysOfWeek)

    # "$value" turns $null into '', so a missing value and an empty one are equal.
    if ("$($Existing.Description)" -ne $Definition.description) { 'description' }
    if ("$($action.Execute)" -ne $Definition.action.execute) { 'action.execute' }
    if ("$($action.Arguments)" -ne $Definition.action.arguments) { 'action.arguments' }
    if ("$($action.WorkingDirectory)" -ne $Definition.action.workingDirectory) { 'action.workingDirectory' }
    if ($currentKey -ne $wantedKey) { 'trigger' }
    if ([bool]$Existing.Settings.Enabled -ne $Definition.enabled) { 'enabled' }
}

function Sync-ScheduledTaskDefinition {
    <#
    .SYNOPSIS
        Registers each task that is missing or differs from its definition.
    .PARAMETER Definition
        Definitions from Read-TaskDefinition, from the pipeline.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [pscustomobject]$Definition
    )

    process {
        $fullName = "$($Definition.path)$($Definition.name)"
        $result = 'Skipped'
        $changes = @()

        # The try is inside process: one broken task must not stop the others.
        try {
            $existing = Get-ScheduledTask -TaskName $Definition.name -TaskPath $Definition.path -ErrorAction SilentlyContinue
            if ($existing) {
                $changes = @(Get-TaskDifference -Definition $Definition -Existing $existing)
            }

            if ($existing -and $changes.Count -eq 0) {
                $result = 'Unchanged'
            }
            elseif ($PSCmdlet.ShouldProcess($fullName, $(if ($existing) { "Update ($($changes -join ', '))" } else { 'Create scheduled task' }))) {
                $actionArgs = @{ Execute = $Definition.action.execute }
                if ($Definition.action.arguments) { $actionArgs.Argument = $Definition.action.arguments }
                if ($Definition.action.workingDirectory) { $actionArgs.WorkingDirectory = $Definition.action.workingDirectory }

                $triggerArgs = switch ($Definition.trigger.type) {
                    'AtStartup' { @{ AtStartup = $true } }
                    'Weekly' { @{ Weekly = $true; DaysOfWeek = @($Definition.trigger.daysOfWeek); At = $Definition.trigger.at } }
                    default { @{ Daily = $true; At = $Definition.trigger.at } }
                }

                $register = @{
                    TaskName    = $Definition.name
                    TaskPath    = $Definition.path
                    Action      = New-ScheduledTaskAction @actionArgs
                    Trigger     = New-ScheduledTaskTrigger @triggerArgs
                    Settings    = New-ScheduledTaskSettingsSet -StartWhenAvailable -Disable:(-not $Definition.enabled)
                    Description = $Definition.description
                    # -Force replaces the existing task, so create and update are the same call.
                    Force       = $true
                }
                $null = Register-ScheduledTask @register -ErrorAction Stop
                $result = if ($existing) { 'Updated' } else { 'Created' }
            }
        }
        catch {
            $result = 'Failed'
            $changes = @($_.Exception.Message)
        }

        [pscustomobject]@{
            Name    = $fullName
            Result  = $result
            Changes = $changes -join ', '
        }
    }
}

# Dot-sourcing (as the tests do) only loads the functions.
if ($MyInvocation.InvocationName -ne '.') {
    $report = @(Read-TaskDefinition -Path $Path | Sync-ScheduledTaskDefinition)
    $report
    exit [int]($report.Result -contains 'Failed')
}
