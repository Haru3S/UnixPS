# SPDX-License-Identifier: GPL-3.0-or-later
# Isolated current-process tests: no live profile or persistent configuration edits.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$manifest = Join-Path $root 'UnixPS.psd1'
function Assert-UnixPS($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
$version = [IO.File]::ReadAllText((Join-Path $root 'version.txt')).Trim()
Assert-UnixPS ($version -cmatch '^\d+\.\d+\.\d+$' -and $version -eq (Test-ModuleManifest $manifest).Version.ToString()) 'version.txt matches the module version'
$original = @{

}
foreach ($name in @('ls', 'type', 'sort', 'tee', 'sleep')) {
    $alias = Get-Alias $name -Scope Global -ErrorAction SilentlyContinue
    if ($alias) {
        $original[$name] = [pscustomobject]@{
            Definition = $alias.Definition
            Options = $alias.Options
            Description = $alias.Description
        }
    }
}
Import-Module $manifest -DisableNameChecking -NoClobber -ArgumentList Native
Assert-UnixPS ((Get-Alias ls).Definition -eq $original.ls.Definition) 'Native mode preserves command resolution'
$core = @(& (Get-Module UnixPS) {
    Find-UnixPSCoreutils
})
Assert-UnixPS ($core.Count -gt 0) 'Coreutils executables discovered without a multicall command'
$directory = $core[0].DirectoryName
Remove-Module UnixPS
# A real function conflict is masked by a direct executable alias, not overwritten.
function global:ls {
    'fixture function'
}
try {
    Import-Module $manifest -DisableNameChecking -NoClobber
    $launcher = & (Get-Module UnixPS) {
        $script:CompatibilityState.NativeColor.ls.Launcher
    }
    Assert-UnixPS ((Get-Alias ls).Definition -eq $launcher) 'Unix mode prefers the native color launcher for ls'
    $resolved = Get-Command type
    if ($resolved.CommandType -eq 'Alias') {
        $resolved = $resolved.ResolvedCommand
    }
    Assert-UnixPS ($resolved.ModuleName -eq 'UnixPS') 'Unix mode resolves type to UnixPS'
    $expectedDiscovery = if ($PSVersionTable.PSVersion.Major -le 5) {
        11
    } else {
        12
    }
    Assert-UnixPS (@(Get-Command -Module UnixPS).Count -eq $expectedDiscovery -and (Get-Module UnixPS).ExportedCommands.Count -eq 12) 'module discovery exposes real functions with only the Windows PowerShell AllScope type alias exception'
    Assert-UnixPS ((Get-Command Get-ChildItem).CommandType -eq 'Cmdlet') 'full PowerShell cmdlet names remain available'
    Assert-UnixPS ((Get-Command (Get-Alias ls).Definition).CommandType -eq 'Application') 'native aliases retain executable targets'
    Assert-UnixPS (-not (Get-Variable __UnixPSAliasBridge -Scope Global -ErrorAction SilentlyContinue)) 'session bridge leaves no global helper variable'
    $result = ls -lah --color=never (Join-Path $root 'UnixPS.psd1')
    Assert-UnixPS (($result -join '') -match 'UnixPS.psd1') 'natural ls -lah invocation works'
    $arguments = @('space value', '', 'quoted"value', 'tail\', 'Unicode-'+[char]0x03bb)
    $actual = @(printf '%s\n' @arguments)
    $expected = @(& (Join-Path $directory 'printf.exe') '%s\n' @arguments)
    Assert-UnixPS (($actual | ConvertTo-Json -Compress) -eq ($expected | ConvertTo-Json -Compress)) 'native alias argument handling matches direct executable invocation'
    false
    Assert-UnixPS ($LASTEXITCODE -eq 1) 'native exit status 1 is preserved'
    true
    Assert-UnixPS ($LASTEXITCODE -eq 0) 'native exit status 0 is preserved'
    $fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $fixture
    try {
        if ($PSVersionTable.PSVersion -ge [version]'7.4') {
            $bytes = [byte[]](0..255)
            $source = Join-Path $fixture 'source.bin'
            $dest = Join-Path $fixture 'dest.bin'
            [IO.File]::WriteAllBytes($source, $bytes)
            cat $source | cat > $dest
            Assert-UnixPS ([Convert]::ToBase64String([IO.File]::ReadAllBytes($dest)) -eq [Convert]::ToBase64String($bytes)) 'native aliases preserve every byte through a pipeline and redirection'
        } else {
            'NOT APPLICABLE: byte preservation requires PowerShell 7.4+'
        }
        & (Join-Path $root 'install.ps1') -ProfilePath (Join-Path $fixture 'profile.ps1')
        Remove-Module UnixPS
        . (Join-Path $fixture 'profile.ps1')
        Assert-UnixPS ((Get-Alias ls).Definition -eq $launcher) 'isolated profile automatically initializes Unix mode'
        Remove-Module UnixPS
        & (Join-Path $root 'uninstall.ps1') -ProfilePath (Join-Path $fixture 'profile.ps1')
        Assert-UnixPS (-not (Test-Path -LiteralPath (Join-Path $fixture 'profile.ps1'))) 'isolated profile installation is reversible'
    } finally {
        $resolved = [IO.Path]::GetFullPath($fixture)
        if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Unsafe fixture cleanup'
        }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
    foreach ($name in $original.Keys) {
        $alias = Get-Alias $name -Scope Global
        Assert-UnixPS ($alias.Definition -eq $original[$name].Definition -and $alias.Options -eq $original[$name].Options -and $alias.Description -eq $original[$name].Description) "unload restores $name and its options"
    }
    Assert-UnixPS ((& (Get-Command ls -CommandType Function).ScriptBlock) -eq 'fixture function') 'masked functions survive module unloading'
    Import-Module $manifest -DisableNameChecking -NoClobber
    Set-Alias ls Get-Date -Scope Global -Option $original.ls.Options -Description 'user changed alias' -Force
    Remove-Module UnixPS
    Assert-UnixPS ((Get-Alias ls).Definition -eq 'Get-Date') 'unload preserves subsequent user alias edits'
    New-Module -Name UnixPSFixtureAliasOwner -ScriptBlock {
        Set-Alias pgrep Get-Date
        Export-ModuleMember -Alias pgrep
    } | Import-Module -Global
    try {
        Import-Module $manifest -DisableNameChecking -NoClobber
        Remove-Module UnixPS
        Assert-UnixPS ((Get-Alias pgrep -Scope Global).ModuleName -eq 'UnixPSFixtureAliasOwner') 'restoration preserves the original module ownership of aliases'
    } finally {
        Remove-Module UnixPSFixtureAliasOwner
    }
} finally {
    if (Get-Module UnixPS) {
        Remove-Module UnixPS
    }
    Remove-Item Function:\global:ls -ErrorAction SilentlyContinue
    foreach ($name in $original.Keys) {
        Set-Alias $name $original[$name].Definition -Scope Global -Option $original[$name].Options -Description $original[$name].Description -Force
    }
}
'Integration checks completed.'
