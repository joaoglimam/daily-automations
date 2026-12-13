BeforeAll {
    . $PSScriptRoot/script.ps1
}

Describe 'Get-Greeting' {
    It 'greets the given name' {
        Get-Greeting -Name 'example' | Should -Be 'Hello from example'
    }
}

Describe 'script.ps1' {
    It 'uses the automation name by default' {
        & $PSScriptRoot/script.ps1 | Should -Be 'Hello from __SLUG__'
    }
}
