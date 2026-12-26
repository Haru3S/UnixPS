# SPDX-License-Identifier: GPL-3.0-or-later
function ConvertTo-UnixPSNativePalette($Command) {
    $colors = @{

    }
    foreach ($role in @('Primary', 'Success', 'Numeric', 'Warning', 'Error', 'Reference', 'Secondary', 'Neutral')) {
        $colors[$role] = $script:Theme[$role]
    }
    if ($Command -eq 'grep') {
        return "ms=$($colors.Warning):mc=$($colors.Warning):fn=$($colors.Primary):ln=$($colors.Numeric):bn=$($colors.Numeric):se=$($colors.Secondary)"
    }
    "di=$($colors.Primary):ln=$($colors.Reference):ex=$($colors.Success):fi=$($colors.Neutral):bd=$($colors.Primary):cd=$($colors.Primary):or=$($colors.Error):mi=$($colors.Error)"
}

function Get-UnixPSCSharpCompiler {
    foreach ($folder in @('Framework64', 'Framework')) {
        $path = Join-Path ([Environment]::GetFolderPath('Windows')) "Microsoft.NET/$folder/v4.0.30319/csc.exe"
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            return $path
        }
    }
    throw 'UnixPS native color launchers require the Windows .NET Framework C# compiler; use Native mode if it is unavailable.'
}

function Invoke-UnixPSCSharpCompiler($Compiler, $Sources, $Output) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $Compiler
    $start.Arguments = '/nologo /codepage:65001 /optimize+ /target:exe /out:"'+$Output+'" '+(($Sources | ForEach-Object {
        '"'+$_+'"'
    }) -join ' ')
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    try {
        $null = $process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(30000)) {
            $process.Kill()
            throw 'UnixPS native color launcher compilation timed out.'
        }
        if ($process.ExitCode -ne 0) {
            throw "UnixPS native color launcher compilation failed: $($stdout.Result) $($stderr.Result)"
        }
    } finally {
        $process.Dispose()
    }
}

function New-UnixPSNativeColorLauncher($Command, $Target, [string]$CacheRoot = (Join-Path $script:UnixPSRoot 'bin/.generated')) {
    $source = Join-Path $script:UnixPSRoot 'native/coreutils-color.cs'
    $palette = ConvertTo-UnixPSNativePalette $Command
    $targetLiteral = $Target.Replace('"', '""')
    $color = $script:Config.Appearance.Color.ToLowerInvariant()
    $respect = $script:Config.Compatibility.RespectNoColor.ToString().ToLowerInvariant()
    $settings = "internal static class Settings { public const string Target = @`"$targetLiteral`"; public const string Command = `"$Command`"; public const string Color = `"$color`"; public const bool RespectNoColor = $respect; public const string Palette = `"$palette`"; }"
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        $key = ([BitConverter]::ToString($hasher.ComputeHash([Text.Encoding]::UTF8.GetBytes([IO.File]::ReadAllText($source)+$settings)))).Replace('-', '').ToLowerInvariant()
    } finally {
        $hasher.Dispose()
    }
    $directory = Join-Path $CacheRoot $key
    $output = Join-Path $directory "$Command.exe"
    if (Test-Path -LiteralPath $output -PathType Leaf) {
        return $output
    }
    $compiler = Get-UnixPSCSharpCompiler
    $null = [IO.Directory]::CreateDirectory($directory)
    $lock = $null
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    while (-not $lock) {
        try {
            $lock = [IO.File]::Open((Join-Path $directory 'build.lock'), [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
        }
        catch [IO.IOException] {
            if ([DateTime]::UtcNow -ge $deadline) {
                throw 'UnixPS native color launcher build is locked by another process.'
            }
            Start-Sleep -Milliseconds 100
        }
    }
    $temporary = Join-Path $directory ([guid]::NewGuid().ToString('N')+'.exe')
    try {
        if (-not (Test-Path -LiteralPath $output -PathType Leaf)) {
            $settingsPath = Join-Path $directory 'settings.cs'
            [IO.File]::WriteAllText($settingsPath, $settings, [Text.UTF8Encoding]::new($false))
            Invoke-UnixPSCSharpCompiler $compiler @($source, $settingsPath) $temporary
            [IO.File]::Move($temporary, $output)
        }
    } finally {
        if ([IO.File]::Exists($temporary)) {
            [IO.File]::Delete($temporary)
        }
        $lock.Dispose()
    }
    $output
}
