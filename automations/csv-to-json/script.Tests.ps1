BeforeAll {
    # -Path is mandatory, and without a value PowerShell would stop and ask for one.
    . $PSScriptRoot/script.ps1 -Path 'NotUsed.csv'

    # Fake server list, test-only values.
    $csvPath = Join-Path $TestDrive 'servers.csv'
    @(
        'Name,Address,Role,Owner'
        'web01, 192.0.2.11 ,web,team-a'
        'db01,192.0.2.21,database,'
    ) | Set-Content -Path $csvPath
}

Describe 'Convert-CsvToJson' {
    It 'converts every row and column to a JSON array' {
        $rows = Convert-CsvToJson -Path $csvPath | ConvertFrom-Json
        $rows.Count | Should -Be 2
        $rows[0].Name | Should -Be 'web01'
        $rows[1].Role | Should -Be 'database'
        $rows[0].PSObject.Properties.Name | Should -Be @('Name', 'Address', 'Role', 'Owner')
    }

    It 'trims spaces and turns empty cells into null' {
        $rows = Convert-CsvToJson -Path $csvPath | ConvertFrom-Json
        $rows[0].Address | Should -Be '192.0.2.11'
        $rows[1].Owner | Should -BeNullOrEmpty
        (Convert-CsvToJson -Path $csvPath -Compress) | Should -Match '"Owner":null'
    }

    It 'keeps only the chosen columns, in the chosen order' {
        $rows = Convert-CsvToJson -Path $csvPath -Column 'Role', 'Name' | ConvertFrom-Json
        $rows[0].PSObject.Properties.Name | Should -Be @('Role', 'Name')
    }

    It 'matches column names without case and keeps the header spelling' {
        $rows = Convert-CsvToJson -Path $csvPath -Column 'name' | ConvertFrom-Json
        $rows[0].PSObject.Properties.Name | Should -Be @('Name')
    }

    It 'fails on an unknown column and lists the real ones' {
        { Convert-CsvToJson -Path $csvPath -Column 'Name', 'Site' } |
            Should -Throw '*Site*Name, Address, Role, Owner*'
    }

    It 'returns an array even for a single row' {
        $onePath = Join-Path $TestDrive 'one.csv'
        'Name,Role', 'web01,web' | Set-Content -Path $onePath
        (Convert-CsvToJson -Path $onePath -Compress) | Should -Be '[{"Name":"web01","Role":"web"}]'
    }

    It 'returns an empty array for a file with only a header' {
        $emptyPath = Join-Path $TestDrive 'empty.csv'
        'Name,Role' | Set-Content -Path $emptyPath
        Convert-CsvToJson -Path $emptyPath | Should -Be '[]'
    }

    It 'reads another delimiter' {
        $semicolonPath = Join-Path $TestDrive 'semicolon.csv'
        'Name;Role', 'web01;web' | Set-Content -Path $semicolonPath
        (Convert-CsvToJson -Path $semicolonPath -Delimiter ';' | ConvertFrom-Json).Role | Should -Be 'web'
    }
}

Describe 'script.ps1' {
    It 'prints the JSON' {
        $json = & $PSScriptRoot/script.ps1 -Path $csvPath -Column Name
        ($json | ConvertFrom-Json).Name | Should -Be @('web01', 'db01')
    }

    It 'writes the JSON to -OutFile' {
        $outPath = Join-Path $TestDrive 'servers.json'
        & $PSScriptRoot/script.ps1 -Path $csvPath -OutFile $outPath | Should -BeNullOrEmpty
        (Get-Content -Path $outPath -Raw | ConvertFrom-Json).Count | Should -Be 2
    }

    It 'writes nothing with -WhatIf' {
        $outPath = Join-Path $TestDrive 'whatif.json'
        & $PSScriptRoot/script.ps1 -Path $csvPath -OutFile $outPath -WhatIf
        $outPath | Should -Not -Exist
    }

    It 'fails when the CSV file does not exist' {
        { & $PSScriptRoot/script.ps1 -Path (Join-Path $TestDrive 'missing.csv') } | Should -Throw
    }
}
