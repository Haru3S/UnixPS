<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Themes

UnixPS bundles Default, Catppuccin Mocha, Dracula, and Nord. Themes supply semantic foreground colors; they do not install a terminal scheme, set a background, or edit Windows Terminal or Oh My Posh. The owner's `Appearance.Theme = 'Catppuccin'` remains configured and resolves to Catppuccin Mocha.

## Configuration and migration

Set `Appearance.Theme` in `config.psd1`, then reload UnixPS. Canonical names are `Default`, `Catppuccin Mocha`, `Dracula`, and `Nord`. `Catppuccin` and `catppuccin-mocha` are compatibility aliases for Catppuccin Mocha. Matching is case insensitive.

Default sends ANSI foreground slots rather than fixed RGB values. Neutral uses SGR 39, the terminal's default foreground. Other roles use the terminal's blue, green, yellow, red, magenta, and bright-black slots. Their actual appearance follows the active terminal palette, as described by Microsoft's [SGR documentation](https://learn.microsoft.com/en-us/windows/console/console-virtual-terminal-sequences#text-formatting). UnixPS does not query or replace that palette. Contrast therefore depends on the user's terminal settings.

The former custom Volcanic and Sakura identifiers now fail import with a migration message listing supported themes. Choose a replacement explicitly; UnixPS never rewrites configuration or silently substitutes a different theme. `Classic` remains a deprecated alias for Default, with a warning that its colors now follow the terminal. The previous ad hoc root-level theme files are replaced by the catalog structure below. Custom profiles must migrate explicitly to that structure.

Color policy remains independent of palette selection. Auto respects terminal capability, output destination, and `NO_COLOR`. Explicit `--color`/`--colour`, plain output, and JSON retain their existing precedence. Existing native `LS_COLORS`/`GREP_COLORS` take precedence over UnixPS's child-only palette defaults. Native precedence mode is unchanged.

## Upstream definitions and attribution

All bundled RGB values retain upstream color names and exact values, including colors unused by the semantic bindings. Revisions are pinned for reproducibility. Full upstream MIT notices are retained in [themes/licenses](../../themes/licenses/); each palette records its author, source, revision, license, and notice filename. UnixPS semantic bindings are project choices, not upstream application mappings or endorsements.

| Scheme | Author / attribution | Exact source | Local notice |
| --- | --- | --- | --- |
| Catppuccin Mocha | Catppuccin contributors | [palette.json, Mocha, 26 colors](https://github.com/catppuccin/palette/blob/07d02aa110ef9eb7e7427afca5c73ba9cf7f8ebd/palette.json) | [MIT](../../themes/licenses/catppuccin-mocha.txt) |
| Dracula | Zeno Rocha and Dracula Theme contributors | [README Dracula palette, 12 entries](https://github.com/dracula/dracula-theme/blob/f7dd2bb6a8a35637a398e8a8a3a0bab5174aa18d/README.md) | [MIT](../../themes/licenses/dracula.txt) |
| Nord | Sven Greb / Arctic Ice Studio | [src/nord.css, 16 colors](https://github.com/nordtheme/nord/blob/1cef71605416a222e57225b544540ce0fcec18d4/src/nord.css) | [MIT](../../themes/licenses/nord.txt) |

## Scheme evaluation

The following upstream projects were reviewed. Catppuccin Mocha preserves the owner's preference; Dracula and Nord replace the two custom palettes with distinct established schemes and small, complete authoritative definitions. The other schemes are suitable candidates for later additions. Keeping the initial catalog focused limits the palette and mapping combinations to validate; it does not imply defects in the deferred schemes.

| Upstream | License | Evaluation |
| --- | --- | --- |
| [Catppuccin](https://github.com/catppuccin/palette) | MIT | Selected Mocha; machine-readable named palette, owner preference. Other flavors deferred. |
| [Dracula](https://github.com/dracula/dracula-theme) | MIT | Selected Dracula; authoritative compact palette. Alucard is a separate upstream scheme and is not bundled. |
| [Nord](https://github.com/nordtheme/nord) | MIT | Selected; stable numbered polar-night, snow-storm, frost, and aurora colors in source CSS. |
| [Tokyo Night](https://github.com/folke/tokyonight.nvim) | Apache-2.0 | Authoritative implementation with Night/Storm/Moon/Day variants and terminal exports. Deferred; any addition must choose a named variant and retain Apache notices. |
| [Gruvbox](https://github.com/morhetz/gruvbox) | MIT/X11 | Original light/dark palettes with contrast variants. Deferred pending an explicit variant selection. |
| [Solarized](https://github.com/altercation/solarized) | MIT | Original paired light/dark design. Deferred; semantic mapping should distinguish the selected appearance. |
| [One Dark](https://github.com/atom/one-dark-syntax) | MIT | Original archived Atom syntax implementation. Deferred; a terminal mapping needs an explicit authoritative source rather than an arbitrary community approximation. |
| [Rosé Pine](https://github.com/rose-pine/rose-pine-palette) | MIT | Authoritative main/Moon/Dawn named palettes. Deferred pending a flavor selection. |

## Internal structure and extension

`themes/catalog.psd1` centralizes canonical profiles, compatibility aliases, deprecated names, and removed identifiers. `themes/palettes/*.psd1` contains palette data and upstream provenance. `themes/roles.psd1` separately maps semantic roles to each palette's own color names. `private/themes.ps1` validates and resolves these into foreground SGR parameters once at import. Formatting and native child palettes consume the same resolved styles.

| Role | Default | Catppuccin Mocha | Dracula | Nord |
| --- | --- | --- | --- | --- |
| Primary | Blue | blue | Purple | nord8 |
| Success | Green | green | Green | nord14 |
| Numeric | Yellow | yellow | Orange | nord13 |
| Warning | Yellow | yellow | Yellow | nord12 |
| Error | Red | red | Red | nord11 |
| Reference | Magenta | mauve | Pink | nord15 |
| Secondary | BrightBlack | subtext0 | Comment | nord9 |
| Neutral | Foreground | text | Foreground | nord4 |

To add a profile, obtain an authoritative palette and applicable notices, record a pinned source revision and exact upstream names/values in a new palette data file, add all eight role bindings, and register a safe file identifier in the catalog. RGB definitions require `Name`, `Kind = 'Rgb'`, `Author`, `Source`, `Revision`, `License`, `LicenseFile`, and a `Colors` hashtable of `#RRGGBB` values. ANSI definitions use `Kind = 'Ansi'` and foreground codes 30–37, 90–97, or 39. No scripts or runtime downloads are needed. Missing licensing, malformed colors, and undefined bindings fail clearly rather than producing partial styling.

Tests cover catalog resolution, aliases and migration, license presence, known upstream values, invalid definitions, foreground-only ANSI defaults, and native palettes. Integration checks exercise native bytes, arguments, statuses, and both precedence modes. `tests/theme-terminal.ps1` renders every profile and exercises native directory styling in an actual terminal. RGB themes require truecolor support; Default deliberately inherits any terminal contrast limitations. Neither scheme selection nor these checks certify accessibility on every background.
