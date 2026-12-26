# SPDX-License-Identifier: GPL-3.0-or-later
function Get-UnixPSWidth {
    try {
        if ($Host.UI.RawUI.WindowSize.Width -gt 0) {
            return [Math]::Max(20, $Host.UI.RawUI.WindowSize.Width)
        }
    } catch {

    }
    80
}
function Test-UnixPSColor($Options) {
    if ($Options.ContainsKey('json') -or $Options.ContainsKey('plain')) {
        return $false
    }
    $mode = $script:Config.Appearance.Color.ToLowerInvariant()
    if ($Options.ContainsKey('color')) {
        $mode = $Options.color
    }
    if ($mode -eq 'never') {
        return $false
    }
    if ($mode -eq 'always') {
        return $true
    }
    if ($script:Config.Compatibility.RespectNoColor -and $null -ne [Environment]::GetEnvironmentVariable('NO_COLOR')) {
        return $false
    }
    $context = Get-Variable -Name UnixPSOutputIsTerminal -ValueOnly -ErrorAction SilentlyContinue
    [bool]$context
}
function Test-UnixPSTerminal {
    if ([Console]::IsOutputRedirected -or $Host.Name -ne 'ConsoleHost' -or $env:TERM -eq 'dumb') {
        return $false
    }
    if ($Host.UI.PSObject.Properties['SupportsVirtualTerminal']) {
        return [bool]$Host.UI.SupportsVirtualTerminal
    }
    [bool]($env:WT_SESSION -or $env:TERM)
}
function Test-UnixPSInvocationOutput($Invocation) {
    if (-not $Invocation -or $Invocation.PipelineLength -gt 1) {
        return $false
    }
    $tokens = $null
    $errors = $null
    if ($Invocation.ScriptName -and (Test-Path -LiteralPath $Invocation.ScriptName -PathType Leaf)) {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Invocation.ScriptName, [ref]$tokens, [ref]$errors)
        $line = $Invocation.ScriptLineNumber
    } else {
        if (-not $Invocation.Line) {
            return $false
        }
        $ast = [System.Management.Automation.Language.Parser]::ParseInput($Invocation.Line, [ref]$tokens, [ref]$errors)
        $line = 1
    }
    $column = $Invocation.OffsetInLine
    $command = $ast.Find({
        param($node)
        $node -is [System.Management.Automation.Language.CommandAst] -and
        $node.Extent.StartLineNumber -eq $line -and
        $node.Extent.StartColumnNumber -le $column -and $node.Extent.EndColumnNumber -ge $column
    }, $true)
    if (-not $command) {
        return $false
    }
    for ($node = $command; $null -ne $node; $node = $node.Parent) {
        if ($node -is [System.Management.Automation.Language.AssignmentStatementAst] -or
        $node -is [System.Management.Automation.Language.SubExpressionAst] -or
        $node -is [System.Management.Automation.Language.ArrayExpressionAst] -or
        $node -is [System.Management.Automation.Language.ParenExpressionAst]) {
            return $false
        }
        if ($node -is [System.Management.Automation.Language.CommandAst] -and $node.Redirections.Count) {
            return $false
        }
        if ($node -is [System.Management.Automation.Language.PipelineAst] -and $node.PipelineElements.Count -gt 1) {
            return $false
        }
    }
    $true
}
function Test-UnixPSOutputContext($Invocation) {
    if (-not (Test-UnixPSTerminal) -or -not (Test-UnixPSInvocationOutput $Invocation)) {
        return $false
    }
    # Inspect external callers too: a function/script can itself be captured or piped.
    foreach ($frame in @(Get-PSCallStack)) {
        $info = $frame.InvocationInfo
        if ($info.MyCommand.ModuleName -eq 'UnixPS') {
            continue
        }
        if (-not [string]::IsNullOrWhiteSpace($info.Line) -and -not (Test-UnixPSInvocationOutput $info)) {
            return $false
        }
    }
    $true
}
function Format-UnixPSStyle($Text, $Role, $Options) {
    if (-not (Test-UnixPSColor $Options)) {
        return [string]$Text
    }
    $esc = [char]27
    "$esc[$($script:Theme[$Role])m$Text$esc[0m"
}
