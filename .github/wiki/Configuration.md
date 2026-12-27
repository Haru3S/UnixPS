<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Configuration

Repository imports read `config.psd1` beside the module. Managed runtime activation reads the separately preserved installation-root configuration. Configuration is a PowerShell data file, not executable customization code. Reload the module after editing it.

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking
```

| Field | Values and effect |
| --- | --- |
| Appearance.Theme | Default, Catppuccin Mocha, Dracula, Nord; Catppuccin is the included Mocha alias. |
| Appearance.Color | Auto, Always, Never; command overrides still apply. Native implicit defaults remain terminal-sensitive. |
| Appearance.Unicode | Boolean; false selects ASCII trees and bars. |
| Appearance.Verbose | Boolean; extended details for commands honoring the shared default. sysinfo remains concise until --full/--verbose. |
| Appearance.Icons | Must remain false; icons are not implemented. |
| Compatibility.CommandMode | Unix or Native. Missing field defaults to Native; included configuration explicitly chooses Unix. |
| Compatibility.StrictArguments | Must remain true; permissive parsing is not implemented. |
| Compatibility.RespectNoColor | Boolean; controls automatic NO_COLOR suppression. |

The included theme is Catppuccin Mocha with automatic color. Configuration validation rejects unsupported settings instead of silently changing files. Removed Volcanic/Sakura identifiers produce migration guidance; choose a supported scheme explicitly. Classic is a deprecated alias for Default with an appearance-change warning.

For one import, the first module argument overrides command mode. The optional second argument selects an explicit configuration file:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking -ArgumentList Native
```

The configuration path override is primarily used by managed activation and isolated tests. It does not rewrite repository configuration. Themes and native launcher palettes are resolved on import; reload to apply changes. See [Appearance](https://github.com/Haru3S/UnixPS/wiki/Appearance), [Coreutils](https://github.com/Haru3S/UnixPS/wiki/Coreutils), and [configuration implementation](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/architecture.md).
