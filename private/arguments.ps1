# SPDX-License-Identifier: GPL-3.0-or-later
# Specs map exact, case-sensitive option spellings to canonical names; ':' takes a value.
# A leading '!' in a spec writes false to the same canonical boolean key, so
# positive/negative forms preserve ordinary last-option precedence.
function Read-UnixPSArguments {
    param([object[]]$Tokens, [hashtable]$Spec, [switch]$StopAtOperand)
    $map = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    foreach ($k in $Spec.Keys) {
        $map.Add($k, $Spec[$k])
    }
    $options = @{

    }
    $operands = [System.Collections.Generic.List[object]]::new()
    $ended = $false
    for ($i = 0; $i -lt $Tokens.Count; $i++) {
        $token = [string]$Tokens[$i]
        if (-not $ended -and $token -eq '--') {
            $ended = $true
            continue
        }
        if ($ended -or $token -eq '-' -or -not $token.StartsWith('-')) {
            $operands.Add($Tokens[$i])
            if ($StopAtOperand) {
                $ended = $true
            }
            continue
        }
        if ($token.StartsWith('--')) {
            $pair = $token.Substring(2).Split([char[]]@('='), 2)
            $name = if ($pair[0] -ceq 'colour') {
                'color'
            } else {
                $pair[0]
            }
            $names = @($name)
            $attached = if ($pair.Count -eq 2) {
                $pair[1]
            } else {
                $null
            }
        } else {
            $names = @($token.Substring(1).ToCharArray() | ForEach-Object {
                [string]$_
            })
            $attached = $null
        }
        for ($j = 0; $j -lt $names.Count; $j++) {
            $name = [string]$names[$j]
            if (-not $map.ContainsKey($name)) {
                throw "unsupported option '$token'; use --help"
            }
            $canonical = $map[$name]
            $takesValue = $canonical.EndsWith(':')
            $negated = $canonical.StartsWith('!')
            $canonical = $canonical.TrimEnd(':').TrimStart('!')
            if ($negated -and $takesValue) {
                throw 'negated options cannot take values'
            }
            if ($takesValue) {
                if (-not $token.StartsWith('--') -and $j + 1 -lt $names.Count) {
                    $value = ($names[($j+1)..($names.Count-1)] -join '')
                    $j = $names.Count
                }
                elseif ($null -ne $attached) {
                    $value = $attached
                }
                else {
                    $i++
                    if ($i -ge $Tokens.Count) {
                        throw "option '$token' requires a value"
                    }
                    $value = [string]$Tokens[$i]
                }
                if ($value.Length -eq 0) {
                    throw "option '$token' requires a nonempty value"
                }
                $options[$canonical] = $value
            } else {
                if ($null -ne $attached) {
                    throw "option '$token' does not take a value"
                }
                $options[$canonical] = -not $negated
            }
        }
    }
    if ($options.ContainsKey('color') -and $options.color -cnotin @('auto', 'always', 'never')) {
        throw 'color must be auto, always, or never'
    }
    [pscustomobject]@{
        Options = $options
        Operands = $operands.ToArray()
    }
}
function Get-UnixPSCommonOptions {
    @{
        help = 'help'
        json = 'json'
        plain = 'plain'
        color = 'color:'
        verbose = 'verbose'
    }
}
function Assert-UnixPSNoOperands($Parsed) {
    if ($Parsed.Operands.Count) {
        throw 'unexpected operand; use --help'
    }
}
function Write-UnixPSHelp($Name, $Description, $Usage, $Options, [switch]$Presentation) {
    "$Name`n$Description`n`nUsage:`n    $Name $Usage`n`nOptions:`n$Options"
    if ($Presentation) {
        '    --json             JSON output (raw data, no ANSI)'
        '    --plain            Plain text, no ANSI'
        '    --color=WHEN       auto, always, never'
        '    --verbose          Extended Windows details'
    }
    '    --help             Show help'
}
