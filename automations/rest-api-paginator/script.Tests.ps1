# The analyzer cannot see that Pester runs BeforeEach and It in the same scope.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Variables set in BeforeEach are used in It blocks.')]
param()

BeforeAll {
    # -Owner is mandatory, and without a value PowerShell would stop and ask for one.
    . $PSScriptRoot/script.ps1 -Owner 'NotUsed'

    # A fake response with the two parts the script reads: the JSON body and the Link header.
    function Get-FakePage {
        param([object[]]$Items, [string]$Next)
        $headers = @{}
        if ($Next) { $headers['Link'] = @("<$Next>; rel=`"next`", <https://api.example.com/last>; rel=`"last`"") }
        [pscustomobject]@{ Content = ConvertTo-Json -InputObject @($Items) -Depth 5; Headers = $headers }
    }

    function Get-FakeRepo {
        param([string]$Name, [int]$Stars)
        [pscustomobject]@{
            name = $Name; stargazers_count = $Stars; forks_count = 1; open_issues_count = 2
            language = 'PowerShell'; archived = $false; updated_at = '2026-12-20T10:00:00Z'
            html_url = "https://github.com/example-org/$Name"
        }
    }
}

Describe 'Get-NextPageUri' {
    It 'returns the rel="next" link' {
        Get-NextPageUri -LinkHeader '<https://api.github.com/x?page=2>; rel="next", <https://api.github.com/x?page=5>; rel="last"' |
            Should -Be 'https://api.github.com/x?page=2'
    }

    It 'returns nothing on the last page' {
        Get-NextPageUri -LinkHeader '<https://api.github.com/x?page=1>; rel="first", <https://api.github.com/x?page=4>; rel="prev"' |
            Should -BeNullOrEmpty
        Get-NextPageUri -LinkHeader $null | Should -BeNullOrEmpty
    }
}

Describe 'Get-PagedItem' {
    BeforeEach {
        $pages = @{
            'https://api.example.com/repos?page=1' = Get-FakePage -Items (Get-FakeRepo a 1), (Get-FakeRepo b 2) -Next 'https://api.example.com/repos?page=2'
            'https://api.example.com/repos?page=2' = Get-FakePage -Items (Get-FakeRepo c 3) -Next 'https://api.example.com/repos?page=3'
            'https://api.example.com/repos?page=3' = Get-FakePage -Items (Get-FakeRepo d 4)
        }
        Mock Invoke-WebRequest { $pages["$Uri"] }
    }

    It 'follows the Link header until the last page' {
        $items = Get-PagedItem -Uri 'https://api.example.com/repos?page=1'
        $items.name | Should -Be 'a', 'b', 'c', 'd'
        Should -Invoke Invoke-WebRequest -Times 3 -Exactly
    }

    It 'stops at MaxPages and warns that more pages exist' {
        $items = Get-PagedItem -Uri 'https://api.example.com/repos?page=1' -MaxPages 2 -WarningVariable warnings -WarningAction SilentlyContinue
        $items.name | Should -Be 'a', 'b', 'c'
        $warnings | Should -BeLike '*more pages*'
    }

    It 'sends the token as a header when GITHUB_TOKEN is set' {
        $env:GITHUB_TOKEN = 'test-only-token'
        try {
            $null = Get-PagedItem -Uri 'https://api.example.com/repos?page=3'
        }
        finally {
            Remove-Item Env:GITHUB_TOKEN
        }
        Should -Invoke Invoke-WebRequest -ParameterFilter { $Headers['Authorization'] -eq 'Bearer test-only-token' }
    }

    It 'sends no Authorization header without a token' {
        $null = Get-PagedItem -Uri 'https://api.example.com/repos?page=3'
        Should -Invoke Invoke-WebRequest -ParameterFilter { -not $Headers.ContainsKey('Authorization') }
    }

    It 'explains a rate limit error' {
        Mock Invoke-WebRequest {
            $response = [System.Net.Http.HttpResponseMessage]::new([System.Net.HttpStatusCode]::Forbidden)
            $response.Headers.Add('X-RateLimit-Remaining', '0')
            throw [Microsoft.PowerShell.Commands.HttpResponseException]::new('Forbidden', $response)
        }
        { Get-PagedItem -Uri 'https://api.example.com/repos?page=1' } | Should -Throw '*rate limit*GITHUB_TOKEN*'
    }
}

Describe 'ConvertTo-RepoRow' {
    It 'keeps the useful fields, most stars first' {
        $rows = (Get-FakeRepo small 3), (Get-FakeRepo big 40) | ConvertTo-RepoRow
        $rows.Name | Should -Be 'big', 'small'
        $rows[0].Stars | Should -Be 40
        $rows[0].UpdatedAt | Should -Be '2026-12-20'
        $rows[0].PSObject.Properties.Name | Should -Be 'Name', 'Stars', 'Forks', 'OpenIssues', 'Language', 'Archived', 'UpdatedAt', 'Url'
    }
}

Describe 'script.ps1' {
    BeforeEach {
        Mock Invoke-WebRequest { Get-FakePage -Items (Get-FakeRepo tools 7), (Get-FakeRepo docs 9) }
        # TestDrive is shared by the tests of one Describe, so start without the file.
        $csv = Join-Path $TestDrive 'repos.csv'
        Remove-Item $csv -ErrorAction SilentlyContinue
    }

    It 'builds the GitHub URL for a user or an organization' {
        $null = Invoke-RepoExport -Owner 'example-org' -OwnerType orgs -OutputPath $csv
        Should -Invoke Invoke-WebRequest -ParameterFilter { $Uri -eq 'https://api.github.com/orgs/example-org/repos?per_page=100&page=1' }
    }

    It 'writes the CSV and returns a summary' {
        $summary = Invoke-RepoExport -Owner 'example-user' -OutputPath $csv
        $summary.Repositories | Should -Be 2
        $summary.Path | Should -Be $csv
        (Import-Csv $csv).Name | Should -Be 'docs', 'tools'
    }

    It 'writes nothing with -WhatIf' {
        $null = Invoke-RepoExport -Owner 'example-user' -OutputPath $csv -WhatIf
        $csv | Should -Not -Exist
    }

    It 'rejects an owner name that GitHub would not accept' {
        { Invoke-RepoExport -Owner 'bad/name' -OutputPath $csv } | Should -Throw
    }
}
