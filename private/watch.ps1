# SPDX-License-Identifier: GPL-3.0-or-later
$script:WatchProcessType = $null
function New-UnixPSWatchProcess($Image, $Arguments) {
    if (-not $script:WatchProcessType) {
        $source = [IO.File]::ReadAllText((Join-Path $script:UnixPSRoot 'native/watch-process.cs'))
        $hash = [Security.Cryptography.SHA256]::Create()
        try {
            $suffix = ([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($source)))).Replace('-', '').Substring(0, 16)
        }
        finally {
            $hash.Dispose()
        }
        $name = "UnixPS.WatchProcess_$suffix"
        if (-not ($name -as [type])) {
            Add-Type -TypeDefinition $source.Replace('WatchProcess', "WatchProcess_$suffix")
        }
        $script:WatchProcessType = $name -as [type]
    }
    $parameters = [object[]]::new(3)
    $parameters[0] = [string]$Image
    $parameters[1] = [string[]]$Arguments
    $parameters[2] = $ExecutionContext.SessionState.Path.CurrentFileSystemLocation.ProviderPath
    $script:WatchProcessType.GetConstructor([type[]]@([string], [string[]], [string])).Invoke($parameters)
}
function Format-UnixPSWatchFrame([string]$Text, [string]$Title, [int]$Width, [int]$Height) {
    $width = [Math]::Max(1, $Width-1)
    $height = [Math]::Max(1, $Height-1)
    $lines = [Collections.Generic.List[string]]::new()
    if ($Title) {
        $lines.Add($Title)
    }
    foreach ($line in ($Text -split '\r?\n')) {
        $lines.Add($line)
    }
    $frame = [Text.StringBuilder]::new()
    $null = $frame.Append("$([char]27)[H$([char]27)[2J")
    for ($i = 0;$i -lt [Math]::Min($height, $lines.Count);$i++) {
        $line = $lines[$i]
        $null = $frame.Append($line.Substring(0, [Math]::Min($line.Length, $width))).Append("`r`n")
    }
    $frame.ToString()
}
function Write-UnixPSWatchFrame($State, [string]$Text, [string]$Title, [switch]$Force) {
    $width = [Console]::WindowWidth
    $height = [Console]::WindowHeight
    if ($Force -or $State.Width -ne $width -or $State.Height -ne $height -or $State.Text -cne $Text) {
        [Console]::Write((Format-UnixPSWatchFrame $Text $Title $width $height))
        $State.Width = $width
        $State.Height = $height
        $State.Text = $Text
    }
}
function Test-UnixPSWatchQuit {
    while ([Console]::KeyAvailable) {
        $key = [Console]::ReadKey($true)
        if ($key.KeyChar -eq [char]3 -or ($key.Key -eq 'C' -and ($key.Modifiers -band [ConsoleModifiers]::Control))) {
            $global:LASTEXITCODE = 130
            return $true
        }
        if ($key.Key -eq 'Q') {
            return $true
        }
    }
    $false
}
