Set-StrictMode -Version Latest
$script:UnixPSRoot = $PSScriptRoot
foreach ($file in @('configuration', 'arguments', 'terminal', 'formatting', 'compatibility')) {
    . (Join-Path $PSScriptRoot "private/$file.ps1")
}
$script:Config = Read-UnixPSConfiguration
foreach ($folder in @('shell', 'system', 'process')) {
    Get-ChildItem (Join-Path $PSScriptRoot "commands/$folder") -Filter '*.ps1' | ForEach-Object { . $_.FullName }
}
Export-ModuleMember -Function which,type,export,unset,free,lscpu,lsblk,lsusb,lspci,pgrep,watch
