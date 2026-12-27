<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Command coverage and precedence

The 0.5.0 audit, revalidated for the 1.0.0 foundation on both supported hosts, found **79 Microsoft Coreutils executables**, **12 UnixPS exports**, and **zero name overlaps** between those two inventories. The executable count includes `coreutils-manager`, an installation-management tool rather than a conventional Unix utility. Installed coreutils file metadata reports version **2026.9.3**; executable version probes report ls (uutils coreutils) 0.11.0, find/xargs 0.10.0, and grep 0.2.0. This is an observed installation, not a minimum version or promise that every installation supplies the same commands.

## Installed executable inventory

All 79 discovered names, alphabetically:

| Range | Commands |
| --- | --- |
| A–C | `arch`, `b2sum`, `base32`, `base64`, `basename`, `basenc`, `cat`, `cksum`, `comm`, `coreutils-manager`, `cp`, `csplit`, `cut` |
| D–F | `date`, `df`, `dirname`, `du`, `echo`, `env`, `expr`, `factor`, `false`, `find`, `fmt`, `fold` |
| G–M | `grep`, `head`, `hostname`, `join`, `link`, `ln`, `ls`, `md5sum`, `mkdir`, `mktemp`, `mv` |
| N–P | `nl`, `nproc`, `numfmt`, `od`, `paste`, `pathchk`, `pr`, `printenv`, `printf`, `ptx`, `pwd` |
| R–S | `readlink`, `realpath`, `rm`, `rmdir`, `seq`, `sha1sum`, `sha224sum`, `sha256sum`, `sha384sum`, `sha512sum`, `shuf`, `sleep`, `sort`, `split`, `stat`, `sum` |
| T–Y | `tac`, `tail`, `tee`, `test`, `touch`, `tr`, `true`, `truncate`, `tsort`, `unexpand`, `uniq`, `unlink`, `uptime`, `wc`, `xargs`, `yes` |

UnixPS exports: `export`, `free`, `lsblk`, `lscpu`, `lspci`, `lsusb`, `pgrep`, `sysinfo`, `type`, `unset`, `watch`, `which`.

## Effective resolution

In an ordinary Unix-mode import, all 79 discovered names resolve through reversible aliases to applications; color-capable tools use native executable launchers. All 12 UnixPS names resolve to UnixPS functions, with the documented Windows PowerShell 5.1 alias bridge for `type`. `Get-Command -Module UnixPS` returns 12 on 7.7.1 and 11 on 5.1; the export table and module-qualified calls retain all 12. Caller-local/constant aliases and caller-defined functions can introduce further conflicts.

There are no Coreutils/UnixPS name overlaps, but there are intentional overlaps with PowerShell defaults:

| Names | Unix mode | Native mode |
| --- | --- | --- |
| `ls`, `cat`, `cp`, `mv`, `rm`, `rmdir`, `mkdir`, `pwd`, `echo`, `sort`, `tee`, `sleep` | Installed Coreutils applications take precedence. | Existing PowerShell aliases/functions retain precedence. |
| `type` | UnixPS command discovery. | Existing Get-Content alias; use `UnixPS\type` for discovery. |
| `find` | Discovered Coreutils find. | Normal resolution, which can select Windows find.exe instead. |
| `ps`, `kill`, `curl`, `wget`, `more` | Not provided or changed by UnixPS. | Normal PowerShell/Windows behavior. |

Full cmdlet names and explicit executable paths remain available. Unix mode affects scripts as well as interactive sessions. Unload and Force-reimport tests verify restoration; no global terminal setting, PSReadLine rewrite, native wrapper function, or Get-Command patch is used.

## Gaps and differences

Common utilities absent from both audited inventories include `awk`, `sed`, `less`, `chmod`, `chown`, `gzip`, `nano`, and `vim`. No application with those names was found on the audited PATH. These are possible separate tools or future compatibility investigations, not planned implementations. PowerShell has alternatives such as Select-String and ForEach-Object, but their object semantics and options differ.

Windows `tar.exe`, `ssh.exe`, `scp.exe`, `curl.exe`, and `more.com` were independently present on PATH, outside the discovered Coreutils package. On 5.1, `curl` and `wget` are Invoke-WebRequest aliases, and `ps`/`kill` remain Get-Process/Stop-Process aliases. Availability and resolution differ by Windows/PowerShell installation. A Windows permission cmdlet is not a POSIX chmod/chown implementation.

Native applications retain their own supported arguments, status and stream behavior. UnixPS does not claim full GNU/POSIX behavior or add missing upstream options. In particular, PowerShell tokenization/quoting, expansion, environment syntax and native argument passing apply before executable invocation; Windows permissions, links, device files and paths differ from Unix. Native byte pipelines require PowerShell 7.4+; 5.1's object pipeline cannot provide that host guarantee. Native color defaults and overrides are described in [native color interoperability](native-color.md).

UnixPS-owned commands deliberately expose a subset of familiar syntax: `export`/`unset` affect process environment only; `which` excludes aliases/functions; `type` understands PowerShell resolution; `free` uses Windows allocated pagefile data; hardware commands use Windows provider records rather than Linux topology; `pgrep` uses .NET regex and cannot read inaccessible command lines; `watch` retains PowerShell script-block semantics with documented cancellation limits. `sysinfo` is a UnixPS-specific safe hardware projection. See the [command guide](../../.github/wiki/Commands.md), [hardware reporting](sysinfo.md), and [watch lifecycle](watch.md).

No compatibility defect requiring another command or precedence change was identified by this inventory audit. Broader hardware, unusual caller scopes, and utility-by-utility GNU option equivalence remain outside this inventory check. Reproduce inventory by calling the private Find-UnixPSCoreutils provider in a disposable imported module, comparing BaseName with ExportedFunctions, and resolving each name through Get-Command; use the existing integration and discovery lifecycle suites to validate behavior in both modes.
