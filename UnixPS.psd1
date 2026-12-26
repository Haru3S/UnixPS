@{
    RootModule = 'UnixPS.psm1'
    ModuleVersion = '0.2.1'
    GUID = 'f61e2169-160c-49e2-a407-58693eb429cc'
    Author = 'Phoxy Fox'
    Description = 'Windows-native Unix command compatibility for PowerShell.'
    PowerShellVersion = '5.1'
    ScriptsToProcess = @('private/session.ps1')
    FunctionsToExport = @('which', 'type', 'export', 'unset', 'free', 'lscpu', 'lsblk', 'lsusb', 'lspci', 'pgrep', 'watch')
    CmdletsToExport = @()
    VariablesToExport = @()
    AliasesToExport = @()
}
