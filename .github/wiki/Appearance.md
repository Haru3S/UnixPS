<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Appearance and themes

| Theme | Behavior |
| --- | --- |
| Default | Uses the terminal's ANSI foreground slots and default foreground; it has no fixed independent palette. |
| Catppuccin Mocha | Exact upstream Mocha colors; selected by the included Catppuccin alias. |
| Dracula | Exact upstream Dracula colors. |
| Nord | Exact upstream Nord colors. |

Select Appearance.Theme in config.psd1 and reload the module. Foreground roles are separate from palette definitions. UnixPS does not change the terminal background, Windows Terminal configuration, font, or Oh My Posh. RGB schemes require truecolor support; Default contrast follows the active terminal palette. [Upstream sources and licenses](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/themes.md) are retained centrally.

```powershell
sysinfo
sysinfo --color=never
sysinfo --colour=always
sysinfo --plain
sysinfo --json
```

Information commands accept both --color and --colour, including attached or separate values: auto, always, never. Internal configuration/help use canonical color. Mixed spellings use last-option precedence. Commands without color support still reject both; native executables retain upstream spelling rules.

Automatic color requires a supported terminal and direct unconsumed output. Assignments, captures, pipelines, redirection and NO_COLOR suppress automatic styling. Explicit always/never override automatic policy. JSON/plain always remain unstyled, including with explicit always. A configured Always can style captured UnixPS text; native implicit defaults deliberately remain terminal-sensitive.

Tables wrap long values and stack fields on narrow screens; widths count characters rather than display cells. Unusual dynamic invocation/custom hosts may need explicit --plain or color controls. [Terminal examples](https://github.com/Haru3S/UnixPS/wiki/Terminal-Examples) provide two command captures and copyable examples; their terminal/theme settings are not asserted. Default follows the active terminal palette rather than a separate fixed UnixPS scheme.
