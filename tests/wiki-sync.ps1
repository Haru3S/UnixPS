# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path $PSScriptRoot ('.tmp-wiki-' + [guid]::NewGuid().ToString('N'))
$source = Join-Path $fixture 'source'
$checkout = Join-Path $fixture 'checkout'
$helper = Join-Path $root 'build/sync-wiki.ps1'
$sha = '1234567890123456789012345678901234567890'
$checks = 0
function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
    $script:checks++
}
function Invoke-FixtureGit([string[]]$Arguments) {
    $result = & git.exe -C $checkout @Arguments 2>&1
    if ($LASTEXITCODE) { throw "Fixture Git operation failed: $result" }
    return $result
}
function Write-Page([string]$Name, [string]$Text) {
    [IO.File]::WriteAllText((Join-Path $source $Name), $Text, [Text.UTF8Encoding]::new($false))
}
function Sync { & $helper -SourceDirectory $source -DestinationDirectory $checkout -SourceCommit $sha }
function Refuses([scriptblock]$Action) {
    $before = Invoke-FixtureGit @('rev-parse', 'HEAD')
    $failed = $false
    try { & $Action } catch { $failed = $true }
    Assert $failed 'Unsafe input was accepted.'
    Assert ((Invoke-FixtureGit @('rev-parse', 'HEAD')) -eq $before) 'Refusal changed history.'
}
try {
    $null = New-Item -ItemType Directory -Path $source, $checkout -Force
    $null = Invoke-FixtureGit @('init', '--initial-branch=main')
    $null = Invoke-FixtureGit @('config', 'user.name', 'Fixture')
    $null = Invoke-FixtureGit @('config', 'user.email', 'fixture@example.invalid')
    $null = Invoke-FixtureGit @('config', 'core.autocrlf', 'false')
    [IO.File]::WriteAllText((Join-Path $checkout 'Home.md'), 'Initialized Wiki')
    $null = Invoke-FixtureGit @('add', '.')
    $null = Invoke-FixtureGit @('-c', 'commit.gpgsign=false', 'commit', '-m', 'Initialize fixture')
    $initial = Invoke-FixtureGit @('rev-parse', 'HEAD')
    $config = [IO.File]::ReadAllText((Join-Path $checkout '.git/config'))
    Write-Page 'Home.md' "# Home`n"
    Write-Page '_Sidebar.md' '[Home](Home)'
    Write-Page '_Footer.md' 'Footer'
    Write-Page 'Old.md' 'Rename me'
    Write-Page 'Delete.md' 'Delete me'
    Write-Page '.gitignore' "*.txt`n"
    Write-Page 'Included.txt' 'Authoritative even when ignored'
    Sync
    Assert ([IO.File]::ReadAllText((Join-Path $checkout 'Home.md')) -eq "# Home`n") 'Home not replaced byte-exactly.'
    Assert ((Invoke-FixtureGit @('ls-files', 'Included.txt')) -eq 'Included.txt') 'Ignored authoritative file was omitted.'
    Assert ((Test-Path (Join-Path $checkout '_Sidebar.md')) -and (Test-Path (Join-Path $checkout '_Footer.md'))) 'Navigation files missing.'
    Assert ((Invoke-FixtureGit @('log', '-1', '--format=%s')) -eq "docs(wiki): synchronize from $sha") 'Source attribution absent.'
    Assert ((Invoke-FixtureGit @('log', '-1', '--format=%an')) -eq 'github-actions[bot]') 'Bot author incorrect.'
    $null = Invoke-FixtureGit @('merge-base', '--is-ancestor', $initial, 'HEAD')
    Assert ([IO.File]::ReadAllText((Join-Path $checkout '.git/config')) -eq $config) 'Git configuration changed.'
    $head = Invoke-FixtureGit @('rev-parse', 'HEAD')
    Sync
    Assert ((Invoke-FixtureGit @('rev-parse', 'HEAD')) -eq $head) 'No-op created a commit.'
    Move-Item -LiteralPath (Join-Path $source 'Old.md') -Destination (Join-Path $source 'Renamed.md')
    Remove-Item -LiteralPath (Join-Path $source 'Delete.md')
    Write-Page 'Home.md' 'Modified home'
    Write-Page 'Added.md' 'New page'
    Sync
    Assert (-not (Test-Path (Join-Path $checkout 'Old.md'))) 'Rename retained old page.'
    Assert (-not (Test-Path (Join-Path $checkout 'Delete.md'))) 'Deleted page retained.'
    Assert (Test-Path (Join-Path $checkout 'Renamed.md')) 'Rename missing.'
    Assert (Test-Path (Join-Path $checkout 'Added.md')) 'Addition missing.'
    Assert ((Invoke-FixtureGit @('status', '--porcelain')).Count -eq 0) 'Checkout is dirty after synchronization.'
    Refuses { & $helper -SourceDirectory (Join-Path $fixture 'missing') -DestinationDirectory $checkout -SourceCommit $sha }
    $empty = Join-Path $fixture 'empty'
    $null = New-Item -ItemType Directory $empty
    Refuses { & $helper -SourceDirectory $empty -DestinationDirectory $checkout -SourceCommit $sha }
    Write-Page 'Home.md' ' '
    Refuses { Sync }
    Remove-Item -LiteralPath (Join-Path $source 'Home.md')
    Refuses { Sync }
    Write-Page 'Home.md' 'Valid home'
    Refuses { & $helper -SourceDirectory $source -DestinationDirectory $source -SourceCommit $sha }
    $null = New-Item -ItemType Directory (Join-Path $source '.git')
    Refuses { Sync }
    Remove-Item -LiteralPath (Join-Path $source '.git')
    # Windows junctions exercise link guards without requiring symlink privilege.
    if ($env:OS -eq 'Windows_NT') {
        $link = Join-Path $source 'escape'
        $null = New-Item -ItemType Junction -Path $link -Target $empty
        try { Refuses { Sync } } finally { [IO.Directory]::Delete($link) }
        $link = Join-Path $checkout 'escape'
        $null = New-Item -ItemType Junction -Path $link -Target $empty
        try { Refuses { Sync } } finally { [IO.Directory]::Delete($link) }
    }
    Assert (Test-Path $empty) 'External directory was removed.'
    [IO.File]::WriteAllText((Join-Path $checkout 'Uncommitted.md'), 'Preserve local work')
    Refuses { Sync }
    Assert ([IO.File]::ReadAllText((Join-Path $checkout 'Uncommitted.md')) -eq 'Preserve local work') 'Dirty checkout was modified.'
    Remove-Item -LiteralPath (Join-Path $checkout 'Uncommitted.md')
    Write-Output "Wiki synchronization: $checks checks passed. No network access."
} finally {
    $full = [IO.Path]::GetFullPath($fixture)
    if ($full.StartsWith($PSScriptRoot + [IO.Path]::DirectorySeparatorChar) -and (Test-Path -LiteralPath $full)) {
        Remove-Item -LiteralPath $full -Recurse -Force
    }
}
