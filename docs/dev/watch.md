<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Interactive watch lifecycle

Interactive watch retains the complete latest snapshot and clips a new frame to current console width/height. It checks dimensions every 50 ms during waits and while a native snapshot is running, repainting after resize without running the command again. Shrinking and expanding restores text from the full cached snapshot. Width still counts characters rather than terminal display cells.

Direct native exe commands, including aliases to the native color launcher, use a lazily compiled in-process Windows helper in native/watch-process.cs. Loading UnixPS does not compile it. The helper type is keyed by source hash so reimporting a new package does not reuse stale helper code; compiled types remain in memory until the host exits. The helper creates a process suspended, assigns it to a private Job Object with KILL_ON_JOB_CLOSE, then resumes it. Descendants join that job. Handle inheritance is restricted to the snapshot's NUL stdin and combined output pipe. Q disposes the job; Ctrl+C is handled as input during this native-watch invocation and sets LASTEXITCODE to 130. The prior input mode is restored in finally alongside cursor visibility and alternate-screen state. No console-wide control signal, name/PID search, or termination of unrelated processes is used.

Native argv uses Windows quoting for literal string operands, including empty/spaced/quoted/Unicode arguments. watch is a text-snapshot utility: it collects combined stdout/stderr using the host Console.OutputEncoding with BOM detection, strips CSI styling and renders text; it is not a byte transport. It does not force UTF-8 over legacy host/native encoding behavior. Child status is retained on completed snapshots. Other native aliases, arguments, separate streams and byte pipelines retain their original direct-executable paths and guarantees. Child stdin is NUL; interactive prompts are not supported. Native descendants are snapshot-owned, including background children that outlive the direct command. Restricted Windows job policies can cause a clear failure; no unsafe termination fallback is used.

Normal CreateProcess descendants inherit the job. Processes created by external services/WMI can be outside it; watch does not chase or terminate such processes by name/PID. Job restrictions and nonstandard executable argument parsers require separate validation.

```powershell
watch -n 0.5 ls -lah
watch -n 1 { Get-Date }
watch --count 2 --no-title { 'finite snapshot' }
```

PowerShell script blocks/functions/scripts and noninteractive finite snapshots retain synchronous invocation in the caller's session. Moving them into another runspace/process would change variable/function/provider access and argument semantics. Q/resize polling cannot run while such a command itself is blocked; ordinary host Ctrl+C remains available and finally restores terminal state. Native processes hidden inside arbitrary script blocks are not automatically assigned to the direct-native job. This limitation is explicit rather than silently changing session semantics. Bat/cmd/shell-specific parsing and interactive native tools are not generalized by the exe path.

tests/watch-native.ps1 validates literal arguments, host text encoding, status/merged text, cancellation of an owned process plus descendant, survival of a separately started process, and clipping/expansion. tests/watch-terminal.ps1 uses an isolated real ConPTY controller to resize 80x24 to 8x3 to 40x10 during a long child, send Q/Ctrl+C, verify restoration sequences/input mode, and check child exit within five seconds on both hosts. A constructor-error fixture also verifies finally restoration. A test-only bootstrap replaces inherited redirected handles before launching the host; it is not part of the runtime payload. Finite/script-block/color tests remain in the normal regression and terminal suites.

Source/API references: [Windows Job Objects](https://learn.microsoft.com/en-us/windows/win32/procthread/job-objects), [ConPTY sessions](https://learn.microsoft.com/en-us/windows/console/creating-a-pseudoconsole-session). New interop/helper code is original GPL-3.0-or-later; no third-party helper binary is bundled.
