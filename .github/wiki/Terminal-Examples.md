<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Terminal examples

These two supplied terminal captures show actual command output. Results depend on the machine. The [screenshot inventory](https://github.com/Haru3S/UnixPS/blob/main/.github/assets/screenshots/README.md) records the supplied files, verified commands, privacy review and image handling.

```powershell
sysinfo
```

![UnixPS sysinfo displaying CPU, GPU, RAM, motherboard and physical storage specifications](https://raw.githubusercontent.com/Haru3S/UnixPS/main/.github/assets/screenshots/sysinfo-summary.png)

```powershell
lsusb; lspci
```

![UnixPS lsusb and lspci displaying USB devices and PCI bus, device and function addresses](https://raw.githubusercontent.com/Haru3S/UnixPS/main/.github/assets/screenshots/device-tools.png)

Additional examples remain available as copyable commands:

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

The screenshots illustrate command output without assigning unverified terminal or theme settings. Default inherits the existing terminal's ANSI colors. See [Appearance](https://github.com/Haru3S/UnixPS/wiki/Appearance) for all four supported themes and color precedence, and [Command Reference](https://github.com/Haru3S/UnixPS/wiki/Commands) for options and limitations.
