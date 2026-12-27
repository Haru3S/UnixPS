# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SourceDirectory,
    [string]$DestinationDirectory,
    [ValidatePattern('^[a-fA-F0-9]{40}$')][string]$SourceCommit,
    [switch]$ValidateOnly
)
$ErrorActionPreference = 'Stop'

function Get-SafeDirectory([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer) { throw 'Expected an ordinary directory.' }
    $full = $item.FullName.TrimEnd([IO.Path]::DirectorySeparatorChar)
    if ($full -eq [IO.Path]::GetPathRoot($item.FullName).TrimEnd([IO.Path]::DirectorySeparatorChar)) {
        throw 'Filesystem roots are not valid synchronization directories.'
    }
    # Check ancestors too: an ordinary child of a junction is still unsafe.
    while ($item) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Linked directories are unsupported.' }
        $item = $item.Parent
    }
    return $full
}

function Assert-SafeTree([string]$Directory, [switch]$Checkout) {
    foreach ($item in Get-ChildItem -LiteralPath $Directory -Force) {
        if ($Checkout -and $item.Name -ceq '.git') { continue }
        if ($item.Name -ieq '.git') { throw 'Nested Git metadata is unsupported.' }
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Linked Wiki entries are unsupported.' }
        if ($item.PSIsContainer) { Assert-SafeTree $item.FullName }
        elseif ($item -isnot [IO.FileInfo]) { throw 'Unsupported Wiki entry.' }
    }
}

function Invoke-WikiGit([string[]]$Arguments) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $output = & git -C $script:destination @Arguments 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = $previous
    if ($code) { throw 'Wiki Git operation failed; checkout was not published.' }
    return $output
}

$source = Get-SafeDirectory $SourceDirectory
Assert-SafeTree $source
$homePage = Join-Path $source 'Home.md'
if (-not (Test-Path -LiteralPath $homePage -PathType Leaf) -or [string]::IsNullOrWhiteSpace([IO.File]::ReadAllText($homePage))) {
    throw 'Wiki source must contain a nonempty Home.md.'
}
if ($ValidateOnly) { return }
if (-not $DestinationDirectory -or -not $SourceCommit) { throw 'DestinationDirectory and SourceCommit are required.' }
$script:destination = Get-SafeDirectory $DestinationDirectory
$comparison = if ($env:OS -eq 'Windows_NT') { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
$separator = [IO.Path]::DirectorySeparatorChar
if ($source.Equals($destination, $comparison) -or $source.StartsWith($destination + $separator, $comparison) -or $destination.StartsWith($source + $separator, $comparison)) {
    throw 'Source and checkout must not overlap.'
}
$metadata = Get-Item -LiteralPath (Join-Path $destination '.git') -Force
if (-not $metadata.PSIsContainer -or ($metadata.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'A standalone Git checkout with ordinary .git directory is required.'
}
Assert-SafeTree $destination -Checkout
$top = [string](Invoke-WikiGit @('rev-parse', '--show-toplevel'))
if (-not ([IO.Path]::GetFullPath($top)).Equals($destination, $comparison)) { throw 'Destination must be the checkout root.' }
$null = Invoke-WikiGit @('rev-parse', '--verify', 'HEAD')
if (Invoke-WikiGit @('status', '--porcelain', '--untracked-files=all')) { throw 'Wiki checkout must be clean.' }

# All roots and descendants are checked before deletion. This checkout is
# disposable; failed copies never create a commit or publish a partial mirror.
foreach ($item in Get-ChildItem -LiteralPath $destination -Force) {
    if ($item.Name -cne '.git') { Remove-Item -LiteralPath $item.FullName -Recurse -Force }
}
foreach ($item in Get-ChildItem -LiteralPath $source -Force) {
    Copy-Item -LiteralPath $item.FullName -Destination $destination -Recurse -Force
}
# Force-add authoritative files even if the source contains ignore rules.
$null = Invoke-WikiGit @('add', '--all', '--force', '--', '.')
if (-not (Invoke-WikiGit @('status', '--porcelain', '--untracked-files=all'))) {
    Write-Output 'Wiki content unchanged.'
    return
}
$null = Invoke-WikiGit @('-c', 'user.name=github-actions[bot]', '-c', 'user.email=41898282+github-actions[bot]@users.noreply.github.com',
    '-c', 'commit.gpgsign=false', 'commit', '-m', "docs(wiki): synchronize from $SourceCommit")
Write-Output "Wiki synchronized from $SourceCommit."
