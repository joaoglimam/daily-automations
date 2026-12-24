# The analyzer cannot see that Pester runs BeforeEach and It in the same scope.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Variables set in BeforeEach are used in It blocks.')]
param()

BeforeAll {
    # -Path is mandatory, and without a value PowerShell would stop and ask for one.
    . $PSScriptRoot/script.ps1 -Path 'NotUsed'

    # Fake secrets, built at run time so no real-looking token is ever stored in Git
    # (push protection would block it, and it should never be there anyway). test-only.
    $script:FakeAws = 'AKIA' + ('TESTONLY' * 2)
    $script:FakeGitHub = 'ghp_' + ('t' * 36)
    $script:FakePem = '-----BEGIN ' + 'RSA PRIVATE KEY-----'
}

Describe 'Find-Secret' {
    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $null = New-Item -ItemType Directory -Path "$root/src", "$root/.git", "$root/node_modules/pkg"
    }

    It 'finds each kind of secret with file, line and rule' {
        Set-Content "$root/src/config.ps1" -Value @(
            '# settings'
            "`$awsKey = '$script:FakeAws'"
            "`$env:GH_TOKEN = '$script:FakeGitHub'"
        )
        Set-Content "$root/src/deploy.key" -Value $script:FakePem, 'MIIEtestonly'
        Set-Content "$root/src/app.env" -Value 'DB_URL=postgres://app:Sup3rS3cret@db.example.com:5432/app', 'api_key = "abcd1234efgh5678"'  # secret-scanner: ignore (fake values for this test)

        $findings = Find-Secret -Path $root | Sort-Object Rule
        $findings.Rule | Should -Be 'AWS access key', 'Generic secret assignment', 'GitHub token', 'Password in URL', 'Private key'
        ($findings | Where-Object Rule -EQ 'AWS access key').Line | Should -Be 2
        ($findings | Where-Object Rule -EQ 'AWS access key').Path | Should -BeLike '*config.ps1'
    }

    It 'never returns the full secret' {
        Set-Content "$root/src/config.ps1" -Value "token: $script:FakeGitHub"
        $finding = Find-Secret -Path $root | Where-Object Rule -EQ 'GitHub token'
        $finding.Match | Should -Be 'ghp_****'
        ($finding | Out-String) | Should -Not -BeLike "*$script:FakeGitHub*"
    }

    It 'skips lines marked with secret-scanner: ignore' {
        Set-Content "$root/src/docs.md" -Value "Example: $script:FakeAws  <!-- secret-scanner: ignore -->"
        Find-Secret -Path $root | Should -BeNullOrEmpty
    }

    It 'skips .git and node_modules folders and binary files' {
        Set-Content "$root/.git/config" -Value "token = $script:FakeGitHub"
        Set-Content "$root/node_modules/pkg/index.js" -Value "const key = '$script:FakeAws'"
        [IO.File]::WriteAllBytes("$root/src/image.png", [byte[]](0, 1, 2) + [Text.Encoding]::ASCII.GetBytes($script:FakeAws))
        Find-Secret -Path $root | Should -BeNullOrEmpty
    }

    It 'does not flag placeholders, variables, environment reads or test-only values' {
        Set-Content "$root/src/app.env" -Value @(
            'password='
            'password = changeme'
            'PASSWORD=${DB_PASSWORD}'
            'token: <your-token-here>'
            'token: process.env.GITHUB_TOKEN'
            '$password = $env:DB_PASSWORD'
            'api_key = "test-only-key-12345"'
        )
        Find-Secret -Path $root | Should -BeNullOrEmpty
    }

    It 'accepts a single file' {
        Set-Content "$root/src/one.txt" -Value $script:FakeAws
        (Find-Secret -Path "$root/src/one.txt").Rule | Should -Be 'AWS access key'
    }
}

Describe 'script.ps1' {
    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $null = New-Item -ItemType Directory -Path $root
    }

    It 'exits with 1 when it finds a secret and 0 when it does not' {
        Set-Content "$root/clean.txt" -Value 'nothing to see here'
        $null = & $PSScriptRoot/script.ps1 -Path $root
        $LASTEXITCODE | Should -Be 0

        Set-Content "$root/leak.txt" -Value $script:FakeAws
        $report = & $PSScriptRoot/script.ps1 -Path $root
        $LASTEXITCODE | Should -Be 1
        $report.Rule | Should -Be 'AWS access key'
    }

    It 'fails for a path that does not exist' {
        { & $PSScriptRoot/script.ps1 -Path "$root/missing" } | Should -Throw
    }
}
