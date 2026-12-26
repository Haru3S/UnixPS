# SPDX-License-Identifier: GPL-3.0-or-later
function which {
    $tokens = $args
    Invoke-UnixPSCommand 'which' -Invocation $MyInvocation -Body {
        $spec = Get-UnixPSCommonOptions
        $spec['a'] = 'all'
        $spec['all'] = 'all'
        $p = Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) {
            Write-UnixPSHelp 'which' 'Locate external commands using PowerShell PATH resolution.' '[-a] COMMAND ...' '    -a, --all          All executable and script matches' -Presentation
            return
        }
        if (-not $p.Operands.Count) {
            throw 'at least one command name is required'
        }
        $rows = @(foreach ($name in $p.Operands) {
            if ([System.Management.Automation.WildcardPattern]::ContainsWildcardCharacters([string]$name)) {
                throw 'wildcard command names are unsupported'
            }
            $found = @(Get-Command -Name ([string]$name) -CommandType Application, ExternalScript -All -ErrorAction SilentlyContinue)
            if (-not $found.Count) {
                $global:LASTEXITCODE = 1
                Write-Error "which: $name not found"
                continue
            }
            if (-not $p.Options['all']) {
                $found = @($found[0])
            }
            foreach ($item in $found) {
                [pscustomobject]@{
                    Name = [string]$name
                    Path = $item.Source
                }
            }
        })
        if ($p.Options['json'] -or $p.Options['verbose'] -or $script:Config.Appearance.Verbose) {
            Write-UnixPSData $rows @('Name', 'Path') $p.Options
        }
        else {
            $rows | ForEach-Object {
                Format-UnixPSStyle $_.Path 'Primary' $p.Options
            }
        }
    }
}
function type {
    $tokens = $args
    Invoke-UnixPSCommand 'type' -Invocation $MyInvocation -Body {
        $spec = Get-UnixPSCommonOptions
        $spec['a'] = 'all'
        $spec['t'] = 'kind'
        $spec['p'] = 'path'
        $p = Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) {
            Write-UnixPSHelp 'type' 'Identify PowerShell command resolution.' '[-a] [-t | -p] NAME ...' "    -a                 All matches`n    -t                 Command type only`n    -p                 Path only for external commands" -Presentation
            return
        }
        if (-not $p.Operands.Count) {
            throw 'at least one command name is required'
        }
        if ($p.Options['kind'] -and $p.Options['path']) {
            throw '-t and -p are mutually exclusive'
        }
        $rows = @(foreach ($name in $p.Operands) {
            if ([System.Management.Automation.WildcardPattern]::ContainsWildcardCharacters([string]$name)) {
                throw 'wildcard command names are unsupported'
            }
            $found = @(Get-Command -Name ([string]$name) -All -ErrorAction SilentlyContinue)
            if (-not $found.Count) {
                $global:LASTEXITCODE = 1
                Write-Error "type: $name not found"
                continue
            }
            if (-not $p.Options['all']) {
                $found = @($found[0])
            }
            foreach ($item in $found) {
                $source = if ($item.CommandType -eq 'Alias') {
                    $item.Definition
                } elseif ($item.Source) {
                    $item.Source
                } else {
                    'session'
                }
                $path = if ($item.CommandType -in @('Application', 'ExternalScript')) {
                    $item.Definition
                } else {
                    ''
                }
                [pscustomobject]@{
                    Name = [string]$name
                    Kind = [string]$item.CommandType
                    Source = $source
                    Path = $path
                }
            }
        })
        if ($p.Options['json']) {
            Write-UnixPSData $rows @('Name', 'Kind', 'Source') $p.Options
        }
        elseif ($p.Options['kind']) {
            $rows | ForEach-Object {
                $_.Kind
            }
        }
        elseif ($p.Options['path']) {
            $rows | Where-Object Path | ForEach-Object {
                $_.Path
            }
        }
        elseif ($p.Options['verbose'] -or $script:Config.Appearance.Verbose) {
            Write-UnixPSData $rows @('Name', 'Kind', 'Source', 'Path') $p.Options
        }
        else {
            $rows | ForEach-Object {
                Format-UnixPSStyle ('{0} is {1} ({2})' -f $_.Name, $_.Kind, $_.Source) 'Neutral' $p.Options
            }
        }
    }
}
