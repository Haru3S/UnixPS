<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Native Coreutils Color Launchers

Unix mode adds automatic terminal colors to color-capable Coreutils commands without putting a PowerShell function between native pipeline stages. The validated package supplies ls and grep. Package-supplied dir/vdir share the ls policy when available; they were absent on the validated machine.

## Native Configuration Research

Installed executable probes and [uutils ls configuration](https://github.com/uutils/coreutils/blob/main/src/uu/ls/src/config.rs) show that LS_COLORS provides a palette but does not enable color. CLICOLOR and LS_OPTIONS probes also did not enable default colors. The [ls option definitions](https://github.com/uutils/coreutils/blob/main/src/uu/ls/src/ls.rs) expose no environment-backed color default. The earlier direct-alias design therefore could not provide flagless native colors.

A PowerShell function wrapper would cause native output to traverse PowerShell objects and could compromise arbitrary bytes. A Windows executable launcher retains PowerShell's native-process stream path. It adds a process and build requirement, both explicitly documented here, rather than silently trading native guarantees for presentation.

## Scope and Policy

Only verified Coreutils executables named ls, grep, dir, or vdir receive launchers. Other executables remain direct aliases. Native precedence mode returns before launcher creation or compilation and keeps its existing aliases. Explicit executable paths bypass UnixPS policy. No PATH change, profile edit, input handler, rendering preference, or terminal theme change is made.

The launcher scans ordinary native option spelling only to choose a default:

- Explicit --color, --color=auto, --color=always, --color=never, and invalid color values are forwarded without an added color argument; Coreutils remains responsible for validation and option order.
- Option values, including grep -e '--color=never', are skipped correctly. The -- terminator stops scanning.
- Without an explicit option, stdout must be a console handle, NO_COLOR must be absent when RespectNoColor is enabled, and Appearance.Color must not be Never. The launcher then prepends --color=auto; otherwise it prepends --color=never.
- Implicit native policy remains terminal-sensitive even when Appearance.Color is Always. Only explicit --color=always forces native color into capture, pipes, or redirection.
- Native ls -f and --zero suppress implicit coloring. Explicit color combinations are left to Coreutils.
- Theme-derived LS_COLORS/GREP_COLORS are set only in the launcher/child environment when the corresponding existing palette is absent. Existing palette strings win.

Coreutils still controls rendering and can reject or suppress colors for unsupported TERM values, including TERM=dumb. UnixPS does not rewrite TERM or force unrelated applications to render ANSI.

## Build and Cache

The tracked source is native/coreutils-color.cs. private/native.ps1 uses the already installed Windows .NET Framework v4 C# compiler, preferring Framework64 and falling back to Framework. Compilation uses UTF-8 source decoding, quiet redirected diagnostics, no visible compiler window, and a bounded timeout. No compiler/package download or machine-wide installation occurs.

The first Unix import compiles a per-command executable under bin/.generated/. Its directory key includes source and immutable settings: discovered target path, command name, color preference, NO_COLOR policy, and theme palette. Reimports reuse the same binary; config/source changes produce a new cache entry. A per-entry file lock coordinates concurrent imports, and successful output is published by moving a temporary executable. Compilation uses a separate .NET Process API and does not replace the caller's LASTEXITCODE with csc's status.

The cache is local, ignored, and writable by the user. Old entries are retained because another session may be executing them. After closing dependent sessions, it may be removed manually and rebuilt on the next Unix import. Missing compiler support or build failure raises an import error and rolls back aliases already changed; it does not silently fall back to a string-based wrapper. Native mode remains available without building launchers.

## Arguments, Handles, and Status

GetCommandLineW supplies the original UTF-16 command line. The launcher removes only its executable-name token and retains the remaining argument text verbatim. It quotes the discovered Coreutils image path, inserts any default color option before the original tail, and invokes CreateProcessW with an explicit application path. It does not reserialize .NET args, expand wildcards, interpret a shell, or translate quoting. Parsed args are used only for color-policy decisions.

The launcher duplicates stdin/stdout/stderr handles with their existing access, uses STARTF_USESTDHANDLES, and restricts child inheritance with a STARTUPINFOEX handle list. Normal stream bytes are never read, decoded, buffered, or rewritten by the launcher. The child inherits the working directory and launcher environment. The launcher waits, returns the child's full exit code, and keeps stderr separate. It starts no new console/process group and handles its own Ctrl+C/Break by waiting for the child; this is not a claim that every console-close or signal scenario has been validated. Launcher startup failures write a diagnostic to stderr and return 127.

Relevant Windows APIs: [GetCommandLineW](https://learn.microsoft.com/en-us/windows/win32/api/processenv/nf-processenv-getcommandlinew), [CreateProcessW](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-createprocessw), and [handle inheritance](https://learn.microsoft.com/en-us/windows/win32/procthread/inheritance).

## Validation and Limits

Both Windows PowerShell 5.1 and PowerShell 7.7.1 run regression, native interoperability, and actual ConPTY checks. Tests compare explicit output/status/stderr with the original executable, check raw command-line equality, and cover empty/quoted/Unicode/wildcard/metacharacter arguments, spaced/Unicode executable paths, option values, termination, palettes, and 1 MiB containing every byte value. On 7.7.1, both a native copy-fixture pipeline and the actual grep launcher preserve binary data through PowerShell redirection. Native mode and alias restoration remain tested.

Windows PowerShell 5.1 itself converts ordinary native pipelines through text; the launcher cannot remove that host limitation. The independent handle test proves that the launcher does not add another conversion. PowerShell 7.4+ retains its supported native byte pipelines.

Remaining costs/limits are the extra .NET Framework process per wrapped call, first-use local compilation, a writable cache, Windows/application-control permissions to execute local binaries, normal Windows command-line length limits (generated executable paths consume part of that limit), and Coreutils' own option/terminal behavior. This is not a reimplementation of Coreutils. ARM64/32-bit Windows, every native signal/console-close scenario, unusual option abbreviations, and maximum-length command lines have not been validated. Native always/palette behavior is tested on the installed version; other Coreutils versions should rerun the checks.
