<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# UnixPS

UnixPS adds a small set of familiar Unix commands and Windows hardware reports to PowerShell. Microsoft Coreutils supplies native file and text utilities; UnixPS supplies twelve complementary commands, reversible command precedence, semantic colors, and optional profile activation. It is a convenience layer, not a Linux environment or complete POSIX implementation.

The 1.0.0 foundation supports Windows PowerShell 5.1 and PowerShell 7.7.1 on the validated Windows x64 environment. Native byte pipelines require PowerShell 7.4 or newer. Production MSI installation, signing and WinGet publication are not provided.

Start with [Getting Started](Getting-Started.md), then use the [Command Reference](Commands.md).

| Guide | Contents |
| --- | --- |
| [Getting Started](Getting-Started.md) | Requirements, session import, optional activation, installation and removal. |
| [Command Reference](Commands.md) | All twelve UnixPS commands, syntax, options, examples and status codes. |
| [Microsoft Coreutils Integration](Coreutils.md) | Native utilities, precedence, argument/stream behavior and automatic color. |
| [Configuration](Configuration.md) | Configuration fields, import overrides and reload behavior. |
| [Appearance and Themes](Appearance.md) | Default, Catppuccin Mocha, Dracula and Nord; color and plain/JSON controls. |
| [Compatibility](Compatibility.md) | PowerShell versions, Windows differences and tested limits. |
| [Troubleshooting](Troubleshooting.md) | Import, discovery, permissions, color, watch and installation issues. |
| [Developer Guide](Developer-Guide.md) | Architecture, validation, packaging and contribution conventions. |
| [Licensing](Licensing.md) | Software, prose, examples and third-party terms. |
| [Terminal Examples](Terminal-Examples.md) | Copyable commands and genuine screenshot capture recipes. |

These portable Markdown sources can be read in the repository or copied into a documentation site. Links within this guide use local Markdown files. No documentation synchronization or centralized Phoxel Wiki integration is included.
