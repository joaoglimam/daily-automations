# The analyzer cannot see that Pester runs BeforeEach and It in the same scope.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Variables set in BeforeEach are used in It blocks.')]
param()

BeforeAll {
    Import-Module "$PSScriptRoot/StructuredLogger.psd1" -Force
}

AfterAll {
    Remove-Module StructuredLogger -ErrorAction SilentlyContinue
}

Describe 'Write-StructuredLog' {
    BeforeEach {
        $log = Join-Path $TestDrive 'app.log'
        Remove-Item "$TestDrive/*" -Recurse -Force -ErrorAction SilentlyContinue
        # A fixed clock, so the timestamps can be compared.
        Mock Get-Date { [datetime]::new(2026, 12, 24, 10, 30, 0, [DateTimeKind]::Utc) } -ModuleName StructuredLogger
    }

    It 'writes one JSON object per line' {
        Write-StructuredLog -Path $log -Message 'Deploy started'
        Write-StructuredLog -Path $log -Message 'Disk almost full' -Level Warning

        $lines = Get-Content $log
        $lines.Count | Should -Be 2
        $lines[0] | Should -Be '{"timestamp":"2026-12-24T10:30:00.0000000Z","level":"INFO","message":"Deploy started"}'
        ($lines[1] | ConvertFrom-Json).level | Should -Be 'WARNING'
    }

    It 'adds the extra fields from -Data after the standard ones' {
        Write-StructuredLog -Path $log -Message 'Request done' -Data ([ordered]@{ status = 200; host = 'web01.example.com' })

        Get-Content $log | Should -Be '{"timestamp":"2026-12-24T10:30:00.0000000Z","level":"INFO","message":"Request done","status":200,"host":"web01.example.com"}'
    }

    It 'skips entries below the minimum level' {
        Write-StructuredLog -Path $log -Message 'Noise' -Level Debug
        Write-StructuredLog -Path $log -Message 'Kept' -Level Error -MinimumLevel Warning
        Write-StructuredLog -Path $log -Message 'Dropped' -Level Info -MinimumLevel Warning

        $entries = Get-Content $log | ConvertFrom-Json
        $entries.message | Should -Be 'Kept'
    }

    It 'writes debug entries when the minimum level is Debug' {
        Write-StructuredLog -Path $log -Message 'Details' -Level Debug -MinimumLevel Debug

        (Get-Content $log | ConvertFrom-Json).level | Should -Be 'DEBUG'
    }

    It 'creates the log folder when it does not exist' {
        $nested = Join-Path $TestDrive 'logs/app/app.log'
        Write-StructuredLog -Path $nested -Message 'First entry'

        $nested | Should -Exist
    }

    It 'rotates the file when the next entry would pass the size limit' {
        Set-Content -Path $log -Value ('x' * 1000) -NoNewline
        Write-StructuredLog -Path $log -Message 'After rotation' -MaxSizeKB 1

        "$log.1" | Should -Exist
        (Get-Content "$log.1" -Raw) | Should -Be ('x' * 1000)
        (Get-Content $log | ConvertFrom-Json).message | Should -Be 'After rotation'
    }

    It 'keeps only MaxFiles old files, the oldest is deleted' {
        Set-Content -Path "$log.2" -Value 'oldest'
        Set-Content -Path "$log.1" -Value 'older'
        Set-Content -Path $log -Value ('x' * 1024) -NoNewline

        Write-StructuredLog -Path $log -Message 'New file' -MaxSizeKB 1 -MaxFiles 2

        (Get-Content "$log.2") | Should -Be 'older'
        (Get-Content "$log.1" -Raw) | Should -Be ('x' * 1024)
        "$log.3" | Should -Not -Exist
    }

    It 'still writes when the caller runs with -WhatIf' {
        $WhatIfPreference = $true
        Write-StructuredLog -Path $log -Message 'Logged during a dry run'

        (Get-Content $log | ConvertFrom-Json).message | Should -Be 'Logged during a dry run'
    }

    It 'takes the path from $PSDefaultParameterValues' {
        $PSDefaultParameterValues['Write-StructuredLog:Path'] = $log
        try {
            Write-StructuredLog 'Short call'
        }
        finally {
            $PSDefaultParameterValues.Remove('Write-StructuredLog:Path')
        }

        (Get-Content $log | ConvertFrom-Json).message | Should -Be 'Short call'
    }

    It 'returns the entry with -PassThru' {
        $entry = Write-StructuredLog -Path $log -Message 'Returned' -Level Error -PassThru

        $entry.level | Should -Be 'ERROR'
        $entry.message | Should -Be 'Returned'
    }

    It 'rejects an unknown level and an empty message' {
        { Write-StructuredLog -Path $log -Message 'x' -Level Fatal } | Should -Throw
        { Write-StructuredLog -Path $log -Message '' } | Should -Throw
    }
}

Describe 'Module manifest' {
    It 'exports only Write-StructuredLog' {
        (Get-Module StructuredLogger).ExportedFunctions.Keys | Should -Be 'Write-StructuredLog'
    }
}
