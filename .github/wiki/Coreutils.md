<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Microsoft Coreutils integration

UnixPS complements independently installed Microsoft Coreutils. The validated installation contains 79 executables: 78 utility names and `coreutils-manager`. None of those names intersects UnixPS's twelve exports. Inventory and versions vary by installation; see the [complete observed coverage](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/command-coverage.md).

## Precedence modes

| Mode | Resolution |
| --- | --- |
| Unix | Prefer discovered Coreutils applications and UnixPS commands through reversible aliases and ordinary module functions. |
| Native | Preserve existing PowerShell aliases/functions and normal resolution. Use module-qualified UnixPS commands where shadowed. |

```powershell
ls -lah
UnixPS\type -a ls
Get-Command -Module UnixPS
Get-ChildItem -Force
```

Unix mode affects scripts too: `ls -Filter` is PowerShell syntax, while `ls -lah` is Coreutils syntax. Prefer full cmdlet names when scripts need PowerShell behavior. Existing caller functions are masked rather than overwritten with NoClobber imports. Constant/caller-local aliases can retain precedence. Remove-Module restores displaced aliases still owned by that module load and preserves later user changes. Force reimport restores the old mode before applying the new one.

UnixPS `type` is command discovery; Native mode's built-in `type` alias invokes Get-Content. On PowerShell 7, ordinary Unix-mode discovery exposes twelve functions. Windows PowerShell 5.1 retains its safe AllScope `type` alias bridge and exposes eleven through Get-Command -Module UnixPS. ExportedCommands and module-qualified calls retain all twelve. Caller-created conflicts can hide further names normally.

## Native arguments, status and streams

Coreutils names resolve to executables, not PowerShell wrapper functions. PowerShell still tokenizes the command line before native execution. Color-capable tools use small native launchers that forward raw argument tails, inherited byte handles, stderr and child exit status; other tools remain direct. Inspect `$LASTEXITCODE` immediately after invocation. Native-to-native byte pipelines require PowerShell 7.4+; 5.1's own text pipelines do not preserve arbitrary binary data. No PSReadLine input rewriting is used.

In Unix mode, `ls` and `grep` automatically color direct terminal output. Package-provided `dir`/`vdir` are supported when discovered. Explicit native `--color=auto`, `always`, and `never` retain upstream behavior. Automatic defaults suppress color for pipes, redirection, NO_COLOR, configured Never, and ls `-f`/`--zero`. Use explicit always to force native color into a pipe. `--colour` support in UnixPS-owned commands does not change native argument spelling.

Existing LS_COLORS/GREP_COLORS win; otherwise launchers use child-only theme defaults. The first import compiles source using the installed Windows Framework compiler into ignored `bin/.generated`; subsequent imports reuse a source/configuration-keyed cache. Each launcher invocation adds a .NET process. A missing compiler fails explicitly; Native mode/direct executable paths bypass launchers. Coreutils itself can suppress colors under TERM=dumb.

`ps`, `kill`, `curl`, `wget`, and `more` are not UnixPS commands. Windows tar, OpenSSH, curl and more applications are independent of the audited Coreutils package. Do not assume that a familiar name has Linux arguments or behavior. See [compatibility](https://github.com/Haru3S/UnixPS/wiki/Compatibility) and [native interoperability details](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/native-color.md).
