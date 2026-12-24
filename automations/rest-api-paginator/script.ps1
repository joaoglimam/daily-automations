<#
.SYNOPSIS
    Exports every public repository of a GitHub user or organization to CSV.
.DESCRIPTION
    The GitHub API returns at most 100 repositories per request. The script follows the
    rel="next" link of the Link header page by page, up to -MaxPages, and writes one row
    per repository: name, stars, forks, open issues, language, archived, last update, URL.
    Without a token GitHub allows 60 requests per hour. Set $env:GITHUB_TOKEN for 5,000;
    the token is only sent as a header and never printed.
.PARAMETER Owner
    The GitHub user or organization name.
.PARAMETER OwnerType
    users (default) or orgs.
.PARAMETER OutputPath
    The CSV file to write. Default: ./repos.csv.
.PARAMETER MaxPages
    Safety limit on the number of requests. Default: 20 (2,000 repositories).
.EXAMPLE
    ./script.ps1 -Owner PowerShell -OwnerType orgs -OutputPath ./powershell-repos.csv
.EXAMPLE
    ./script.ps1 -Owner example-user -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$')]
    [string]$Owner,

    [ValidateSet('users', 'orgs')]
    [string]$OwnerType = 'users',

    [ValidateNotNullOrEmpty()]
    [string]$OutputPath = './repos.csv',

    [ValidateRange(1, 1000)]
    [int]$MaxPages = 20
)

function Get-NextPageUri {
    <#
    .SYNOPSIS
        Returns the rel="next" URL of a Link header, or nothing on the last page.
    .PARAMETER LinkHeader
        The Link header, for example: <https://api.github.com/...&page=2>; rel="next", <...>; rel="last"
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([string[]]$LinkHeader)

    if (($LinkHeader -join ',') -match '<([^>]+)>\s*;\s*rel="next"') {
        $Matches[1]
    }
}

function Get-PagedItem {
    <#
    .SYNOPSIS
        Requests a GitHub API URL and every following page, and returns all the items.
    .PARAMETER Uri
        The first page.
    .PARAMETER MaxPages
        The most pages to request.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [string]$Uri,

        [ValidateRange(1, 1000)]
        [int]$MaxPages = 20
    )

    $headers = @{
        Accept                 = 'application/vnd.github+json'
        'X-GitHub-Api-Version' = '2022-11-28'
    }
    if ($env:GITHUB_TOKEN) {
        $headers['Authorization'] = "Bearer $env:GITHUB_TOKEN"
    }

    $next = $Uri
    $page = 0
    while ($next -and $page -lt $MaxPages) {
        $page++
        Write-Verbose "Page ${page}: $next"
        try {
            # Invoke-WebRequest, not Invoke-RestMethod, because the Link header is needed.
            $response = Invoke-WebRequest -Uri $next -Headers $headers -ErrorAction Stop
        }
        catch [Microsoft.PowerShell.Commands.HttpResponseException] {
            $status = [int]$_.Exception.Response.StatusCode
            $remaining = $null
            $null = $_.Exception.Response.Headers.TryGetValues('X-RateLimit-Remaining', [ref]$remaining)
            if ($status -in 403, 429 -and "$remaining" -eq '0') {
                throw "GitHub API rate limit reached. Wait an hour or set GITHUB_TOKEN to a token."
            }
            throw "GitHub API returned HTTP $status for $next"
        }

        # foreach sends each repository down the pipeline, not one array per page.
        foreach ($item in ($response.Content | ConvertFrom-Json)) {
            $item
        }
        $next = Get-NextPageUri -LinkHeader $response.Headers['Link']
    }

    if ($next) {
        Write-Warning "Stopped after $MaxPages pages; more pages exist. Raise -MaxPages to get them."
    }
}

function ConvertTo-RepoRow {
    <#
    .SYNOPSIS
        Turns GitHub repository objects into flat CSV rows, most stars first.
    .PARAMETER Repository
        A repository object from the GitHub API.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [pscustomobject]$Repository
    )

    begin { $rows = [System.Collections.Generic.List[object]]::new() }
    process {
        $rows.Add([pscustomobject]@{
                Name       = $Repository.name
                Stars      = [int]$Repository.stargazers_count
                Forks      = [int]$Repository.forks_count
                OpenIssues = [int]$Repository.open_issues_count
                Language   = $Repository.language
                Archived   = [bool]$Repository.archived
                # ConvertFrom-Json may already have turned the text into a DateTime.
                UpdatedAt  = ([datetime]$Repository.updated_at).ToUniversalTime().ToString('yyyy-MM-dd')
                Url        = $Repository.html_url
            })
    }
    end { $rows | Sort-Object -Property Stars -Descending }
}

function Invoke-RepoExport {
    <#
    .SYNOPSIS
        Fetches every repository of a GitHub owner and writes them to CSV.
    .PARAMETER Owner
        The GitHub user or organization name.
    .PARAMETER OwnerType
        users or orgs.
    .PARAMETER OutputPath
        The CSV file to write.
    .PARAMETER MaxPages
        The most pages to request.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$')]
        [string]$Owner,

        [ValidateSet('users', 'orgs')]
        [string]$OwnerType = 'users',

        [ValidateNotNullOrEmpty()]
        [string]$OutputPath = './repos.csv',

        [ValidateRange(1, 1000)]
        [int]$MaxPages = 20
    )

    $uri = "https://api.github.com/$OwnerType/$Owner/repos?per_page=100&page=1"
    $rows = @(Get-PagedItem -Uri $uri -MaxPages $MaxPages | ConvertTo-RepoRow)

    if ($PSCmdlet.ShouldProcess($OutputPath, "Write $($rows.Count) repositories to CSV")) {
        $rows | Export-Csv -Path $OutputPath -Encoding utf8 -Confirm:$false
    }

    [pscustomobject]@{
        Owner        = $Owner
        Repositories = $rows.Count
        Path         = $OutputPath
    }
}

# Dot-sourcing (as the tests do) only loads the functions.
if ($MyInvocation.InvocationName -ne '.') {
    Invoke-RepoExport @PSBoundParameters
}
