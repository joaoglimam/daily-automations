BeforeAll {
    . $PSScriptRoot/script.ps1

    function Get-FakeDisk([string]$Drive, $Size, $FreeSpace) {
        [pscustomobject]@{ DeviceID = $Drive; Size = $Size; FreeSpace = $FreeSpace }
    }
}

Describe 'Get-DiskSpaceReport' {
    BeforeEach {
        Mock Get-CimInstance {
            Get-FakeDisk 'C:' 200GB 20GB    # 10% free
            Get-FakeDisk 'D:' 100GB 15GB    # 15% free
            Get-FakeDisk 'E:' 100GB 80GB    # 80% free
        }
    }

    It 'returns only the drives below the default threshold of 15%' {
        (Get-DiskSpaceReport).Drive | Should -Be 'C:'
    }

    It 'does not report a drive exactly at the threshold' {
        (Get-DiskSpaceReport -ThresholdPercent 15).Drive | Should -Not -Contain 'D:'
    }

    It 'uses a custom threshold and lists the fullest drive first' {
        (Get-DiskSpaceReport -ThresholdPercent 90).Drive | Should -Be 'C:', 'D:', 'E:'
    }

    It 'returns sizes in GB and the free percentage as numbers' {
        $report = Get-DiskSpaceReport
        $report.SizeGB | Should -Be 200
        $report.FreeGB | Should -Be 20
        $report.FreePercent | Should -Be 10
    }

    It 'compares the exact percentage, not the rounded one' {
        Mock Get-CimInstance { Get-FakeDisk 'C:' 100000 14999 }    # 14.999% rounds to 15
        (Get-DiskSpaceReport).Drive | Should -Be 'C:'
    }

    It 'returns nothing when every drive has enough space' {
        Get-DiskSpaceReport -ThresholdPercent 5 | Should -BeNullOrEmpty
    }

    It 'skips drives that report no size' {
        Mock Get-CimInstance {
            Get-FakeDisk 'F:' $null $null
            Get-FakeDisk 'G:' 0 0
        }
        Get-DiskSpaceReport | Should -BeNullOrEmpty
    }

    It 'asks only for local fixed disks' {
        Get-DiskSpaceReport
        Should -Invoke Get-CimInstance -Times 1 -Exactly -ParameterFilter {
            $ClassName -eq 'Win32_LogicalDisk' -and $Filter -eq 'DriveType = 3'
        }
    }

    It 'rejects a threshold of <_>' -ForEach 0, 101 {
        { Get-DiskSpaceReport -ThresholdPercent $_ } | Should -Throw '*ThresholdPercent*'
    }
}

Describe 'script.ps1' {
    It 'passes the threshold to the report' {
        Mock Get-CimInstance { Get-FakeDisk 'E:' 100GB 80GB }
        (& $PSScriptRoot/script.ps1 -ThresholdPercent 90).Drive | Should -Be 'E:'
    }
}
