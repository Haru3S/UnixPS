# SPDX-License-Identifier: GPL-3.0-or-later
function Read-UnixPSTheme {
    [CmdletBinding()]
    param([string]$Name)
    $directory = Join-Path $script:UnixPSRoot 'themes'
    $catalog = Import-PowerShellDataFile (Join-Path $directory 'catalog.psd1')
    if ([string]::IsNullOrWhiteSpace($Name)) {
        throw 'UnixPS: Appearance.Theme must name a supported theme.'
    }
    if ($catalog.Removed.ContainsKey($Name)) {
        throw "UnixPS: theme '$Name' was removed. $($catalog.Removed[$Name]) Your configuration has not been changed."
    }
    $selected = $Name
    if ($catalog.Aliases.ContainsKey($selected)) {
        $selected = $catalog.Aliases[$selected]
    }
    if (-not $catalog.Profiles.ContainsKey($selected)) {
        throw "UnixPS: unknown theme '$Name'. Supported themes: $(($catalog.Profiles.Keys | Sort-Object) -join ', '). Add custom profiles to themes/catalog.psd1; your configuration has not been changed."
    }
    $file = $catalog.Profiles[$selected]
    if ($file -notmatch '^[A-Za-z0-9_-]+$') {
        throw "UnixPS: invalid palette file identifier for '$selected'."
    }
    $palette = Import-PowerShellDataFile (Join-Path $directory "palettes/$file.psd1")
    if ($palette['Colors'] -isnot [hashtable] -or $palette['Kind'] -notin @('Rgb', 'Ansi') -or -not $palette['Name']) {
        throw "UnixPS: invalid palette definition '$file'."
    }
    if ($palette.Kind -eq 'Rgb') {
        foreach ($field in @('Author', 'Source', 'Revision', 'License', 'LicenseFile')) {
            if (-not $palette.ContainsKey($field) -or -not $palette[$field]) {
                throw "UnixPS: RGB palette '$file' requires $field metadata."
            }
        }
        if ($palette.LicenseFile -notmatch '^[A-Za-z0-9._-]+$' -or -not (Test-Path -LiteralPath (Join-Path $directory "licenses/$($palette.LicenseFile)") -PathType Leaf)) {
            throw "UnixPS: license notice missing for palette '$file'."
        }
    }
    $colors = @{

    }
    foreach ($key in $palette.Colors.Keys) {
        $value = [string]$palette.Colors[$key]
        if ($palette.Kind -eq 'Rgb') {
            if ($value -notmatch '^#[0-9A-Fa-f]{6}$') {
                throw "UnixPS: palette '$file' color '$key' must be #RRGGBB."
            }
            $rgb = 0, 2, 4 | ForEach-Object {
                [Convert]::ToInt32($value.Substring($_+1, 2), 16)
            }
            $colors[$key] = '38;2;'+($rgb -join ';')
        } else {
            if ($value -notmatch '^(3[0-7]|9[0-7]|39)$') {
                throw "UnixPS: palette '$file' color '$key' must be a foreground ANSI slot."
            }
            $colors[$key] = $value
        }
    }
    $roleTables = Import-PowerShellDataFile (Join-Path $directory 'roles.psd1')
    if (-not $roleTables.ContainsKey($selected) -or $roleTables[$selected] -isnot [hashtable]) {
        throw "UnixPS: semantic bindings missing for '$selected'."
    }
    $bindings = $roleTables[$selected]
    $styles = @{

    }
    foreach ($role in @('Primary', 'Success', 'Numeric', 'Warning', 'Error', 'Reference', 'Secondary', 'Neutral')) {
        if (-not $bindings.ContainsKey($role) -or -not $colors.ContainsKey($bindings[$role])) {
            throw "UnixPS: theme '$selected' role '$role' must reference a defined palette color."
        }
        $styles[$role] = $colors[$bindings[$role]]
    }
    if ($catalog.Deprecated.ContainsKey($Name)) {
        Write-Warning "UnixPS: $($catalog.Deprecated[$Name])"
    }
    [pscustomobject]@{
        Name = $palette.Name
        Palette = $palette
        Bindings = $bindings
        Styles = $styles
    }
}
