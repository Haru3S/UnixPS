# SPDX-License-Identifier: GPL-3.0-or-later
# Shared by installation scripts only; never loaded into the interactive module.
function Resolve-UnixPSProfilePath([string]$Path) {
    $resolved = [IO.Path]::GetFullPath($Path)
    $userRoot = [IO.Path]::GetFullPath($HOME).TrimEnd('\')+'\'
    if (-not $resolved.StartsWith($userRoot, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'UnixPS only modifies profiles inside the current user directory.'
    }
    $ancestor = $resolved
    while ($ancestor) {
        if (Test-Path -LiteralPath $ancestor) {
            if ((Get-Item -LiteralPath $ancestor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Profile paths through links are unsupported: $ancestor"
            }
        }
        $ancestor = [IO.Path]::GetDirectoryName($ancestor)
    }
    $resolved
}
function Get-UnixPSProfileEncoding([byte[]]$Bytes) {
    if ($Bytes.Length -ge 4 -and (($Bytes[0] -eq 255 -and $Bytes[1] -eq 254 -and $Bytes[2] -eq 0 -and $Bytes[3] -eq 0) -or ($Bytes[0] -eq 0 -and $Bytes[1] -eq 0 -and $Bytes[2] -eq 254 -and $Bytes[3] -eq 255))) {
        throw 'UTF-32 profiles are unsupported; use UTF-8 or UTF-16.'
    }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 255 -and $Bytes[1] -eq 254) {
        return [Text.UnicodeEncoding]::new($false, $false, $true)
    }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 254 -and $Bytes[1] -eq 255) {
        return [Text.UnicodeEncoding]::new($true, $false, $true)
    }
    # Reject unsupported legacy encodings rather than corrupting the existing file.
    $encoding = [Text.UTF8Encoding]::new($false, $true)
    $null = $encoding.GetString($Bytes)
    $encoding
}
function Write-UnixPSProfileBytes([string]$Path, [byte[]]$Bytes) {
    $temporary = $Path+'.'+[guid]::NewGuid().ToString('N')+'.unixps.tmp'
    try {
        [IO.File]::WriteAllBytes($temporary, $Bytes)
        if ([IO.File]::Exists($Path)) {
            [IO.File]::Replace($temporary, $Path, [System.Management.Automation.Language.NullString]::Value)
        }
        else {
            [IO.File]::Move($temporary, $Path)
        }
    } finally {
        if ([IO.File]::Exists($temporary)) {
            [IO.File]::Delete($temporary)
        }
    }
}
function Find-UnixPSBytes([byte[]]$Haystack, [byte[]]$Needle) {
    for ($i = 0;$i -le $Haystack.Length-$Needle.Length;$i++) {
        $same = $true
        for ($j = 0;$j -lt $Needle.Length;$j++) {
            if ($Haystack[$i+$j] -ne $Needle[$j]) {
                $same = $false
                break
            }
        }
        if ($same) {
            return $i
        }
    }
    -1
}
