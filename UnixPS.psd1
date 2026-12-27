# SPDX-License-Identifier: GPL-3.0-or-later
@{
    RootModule = 'UnixPS.psm1'
    ModuleVersion = '1.1.0'
    GUID = 'f61e2169-160c-49e2-a407-58693eb429cc'
    Author = 'Phoxy Fox'
    Description = 'Windows-native Unix command compatibility for PowerShell.'
    PowerShellVersion = '5.1'
    ScriptsToProcess = @('private/session.ps1')
    FunctionsToExport = @('which', 'type', 'export', 'unset', 'free', 'lscpu', 'lsblk', 'lsusb', 'lspci', 'pgrep', 'watch', 'sysinfo')
    CmdletsToExport = @()
    VariablesToExport = @()
    AliasesToExport = @()
    PrivateData = @{
        PSData = @{
            LicenseUri = 'https://www.gnu.org/licenses/gpl-3.0.html'
        }
        Licensing = @{
            Software = 'GPL-3.0-or-later'
            Documentation = 'CC-BY-4.0'
            DocumentationCode = 'GPL-3.0-or-later'
            AgentInstructions = 'GPL-3.0-or-later'
            ScopeFile = 'licenses/README.md'
            ThirdPartyNotices = 'licenses/THIRD-PARTY-NOTICES.md'
        }
    }
}
