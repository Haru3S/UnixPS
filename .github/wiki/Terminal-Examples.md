<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Terminal examples

These commands run actual utilities; results depend on the machine. No terminal screenshots are currently included. The [capture guide and asset inventory](https://github.com/Haru3S/UnixPS/blob/main/.github/assets/screenshots/README.md) records the pending genuine captures, privacy review and four-theme procedure. Images must be real terminal captures, not reconstructed output.

```powershell
ls -lah
UnixPS\type -t ls
sysinfo
sysinfo --full --partitions
free -h --verbose
lscpu
lsblk -f
lsusb
lspci
watch -n 1 --count 5 { Get-Date -Format T }
```

Run ls after a Unix-mode import with Coreutils installed. The inventory commands can expose identifying information in JSON/verbose mode; inspect output before capture. Default sysinfo is designed for sharing but firmware strings and optional custom mount paths still merit review. Avoid copying clipboard contents or unrelated terminal history into documentation.

Compare Default, Catppuccin Mocha, Dracula and Nord in isolated sessions with consistent framing. Default inherits the existing terminal's ANSI colors; document that palette rather than depicting Default as a fixed UnixPS theme. See [Appearance](https://github.com/Haru3S/UnixPS/wiki/Appearance) for color precedence and [Command Reference](https://github.com/Haru3S/UnixPS/wiki/Commands) for options and limitations.
