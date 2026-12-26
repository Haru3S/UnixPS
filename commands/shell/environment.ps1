# SPDX-License-Identifier: GPL-3.0-or-later
function export {
    $tokens = $args
    Invoke-UnixPSCommand 'export' -Invocation $MyInvocation -Body {
        $p = Read-UnixPSArguments $tokens @{
            help = 'help'
            p = 'print'
        }
        if ($p.Options['help']) {
            Write-UnixPSHelp 'export' 'Set process environment variables.' '[NAME=VALUE ...] | -p' '    -p                 List process environment'
            return
        }
        if ($p.Options['print'] -and $p.Operands.Count) {
            throw '-p does not accept assignments'
        }
        if (-not $p.Operands.Count) {
            [Environment]::GetEnvironmentVariables('Process').GetEnumerator() | Sort-Object Key | ForEach-Object {
                '{0}={1}' -f $_.Key, $_.Value
            }
            return
        }
        $assignments = foreach ($operand in $p.Operands) {
            $pair = ([string]$operand).Split([char[]]@('='), 2)
            if ($pair[0] -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') {
                throw "invalid environment name '$($pair[0])'"
            }
            if ($pair.Count -ne 2) {
                throw 'use NAME=VALUE; PowerShell variables are not shell export variables'
            }
            if ($pair[1].Contains([string][char]0)) {
                throw 'environment values cannot contain NUL'
            }
            if ($pair[1].Length -eq 0) {
                throw 'empty environment values are not portable to Windows PowerShell 5.1; use unset to remove a variable'
            }
            [pscustomobject]@{
                Name = $pair[0]
                Value = $pair[1]
            }
        }
        foreach ($assignment in $assignments) {
            [Environment]::SetEnvironmentVariable($assignment.Name, $assignment.Value, 'Process')
        }
    }
}
function unset {
    $tokens = $args
    Invoke-UnixPSCommand 'unset' -Invocation $MyInvocation -Body {
        $p = Read-UnixPSArguments $tokens @{
            help = 'help'
            v = 'variables'
        }
        if ($p.Options['help']) {
            Write-UnixPSHelp 'unset' 'Remove process environment variables.' '[-v] NAME ...' '    -v                 Environment variables only'
            return
        }
        if (-not $p.Operands.Count) {
            throw 'at least one environment name is required'
        }
        foreach ($name in $p.Operands) {
            if ([string]$name -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') {
                throw "invalid environment name '$name'"
            }
        }
        foreach ($name in $p.Operands) {
            [Environment]::SetEnvironmentVariable([string]$name, $null, 'Process')
        }
    }
}
