# SPDX-License-Identifier: GPL-3.0-or-later
# ScriptsToProcess runs in the caller's session. Keep alias ownership there so
# Remove-Module cannot remove aliases restored by OnRemove. The bridge is consumed
# immediately by the root module; no helper function or variable remains exported.
if (Get-Variable -Name __UnixPSAliasBridge -Scope Global -ErrorAction SilentlyContinue) {
    throw 'UnixPS: pending session bridge already exists.'
}
Set-Variable -Name __UnixPSAliasBridge -Scope Global -Value {
    param($Action, $Parameters)
    if ($Action -eq 'Set') {
        Set-Alias @Parameters
    }
    elseif ($Action -eq 'Function') {
        Get-Item -LiteralPath ('Function:'+$Parameters.Name) -ErrorAction SilentlyContinue
    }
    elseif ($Action -eq 'Functions') {
        Get-ChildItem Function:
    }
    elseif ($Action -eq 'Remove') {
        if (Get-Command Remove-Alias -ErrorAction SilentlyContinue) {
            Remove-Alias -Name $Parameters.Name -Scope Global -Force
        }
        else {
            Remove-Item -LiteralPath ('Alias:'+$Parameters.Name) -Force
        }
    }
}
