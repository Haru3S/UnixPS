// SPDX-License-Identifier: GPL-3.0-or-later
// Windows-only color policy launcher. Normal stdin/stdout/stderr never enter .NET.
// Settings are compiled per discovered executable/configuration by private/native.ps1.
using System;
using System.Collections;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

internal static class UnixPSColorLauncher
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct StartupInfo
    {
        public int Size;
        public string Reserved, Desktop, Title;
        public int X, Y, XSize, YSize, XCount, YCount, Fill, Flags;
        public short Show, ReservedSize;
        public IntPtr ReservedBytes, Input, Output, Error;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct StartupInfoEx
    {
        public StartupInfo Info;
        public IntPtr Attributes;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ProcessInfo
    {
        public IntPtr Process, Thread;
        public uint ProcessId, ThreadId;
    }

    private delegate bool ControlHandler(uint control);
    private static readonly ControlHandler Handler = delegate (uint control)
    {
        return control == 0 || control == 1;
    };
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr GetCommandLineW();
    [DllImport("kernel32.dll")]
    private static extern IntPtr GetStdHandle(int kind);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetConsoleMode(IntPtr handle, out uint mode);
    [DllImport("kernel32.dll")]
    private static extern IntPtr GetCurrentProcess();
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool DuplicateHandle(IntPtr sourceProcess, IntPtr source, IntPtr targetProcess, out IntPtr target, uint access, bool inherit, uint options);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attribute, IntPtr value, IntPtr size, IntPtr previous, IntPtr returned);
    [DllImport("kernel32.dll")]
    private static extern void DeleteProcThreadAttributeList(IntPtr list);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool CreateProcessW(string application, StringBuilder command, IntPtr processSecurity, IntPtr threadSecurity, bool inheritHandles, uint flags, IntPtr environment, string directory, ref StartupInfoEx startup, out ProcessInfo process);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetExitCodeProcess(IntPtr handle, out uint code);
    [DllImport("kernel32.dll")]
    private static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll")]
    private static extern bool SetConsoleCtrlHandler(ControlHandler handler, bool add);
    private static string RawTail(string command)
    {
        int i = 0;
        while (i < command.Length && Char.IsWhiteSpace(command[i]))
            i++;
        bool quoted = false;
        // Windows argv[0] parsing: quotes delimit the executable name, not operands.
        for (; i < command.Length; i++)
        {
            if (command[i] == '"')
                quoted = !quoted;
            else if (!quoted && Char.IsWhiteSpace(command[i]))
                break;
        }

        return command.Substring(i);
    }

    private static bool TakesLongValue(string option)
    {
        string values = Settings.Command == "grep" ? "|regexp|file|max-count|label|binary-files|directories|devices|include|exclude|exclude-from|exclude-dir|after-context|before-context|context|group-separator|" : "|format|tabsize|quoting-style|time|hide|ignore|sort|width|block-size|indicator-style|time-style|";
        return values.IndexOf("|" + option + "|", StringComparison.Ordinal) >= 0;
    }

    private static bool HasExplicitColor(string[] args, out bool disableImplicit)
    {
        disableImplicit = false;
        string shortValues = Settings.Command == "grep" ? "efmABCDd" : "ITw";
        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i];
            if (arg == "--")
                break;
            if (arg == "--color" || arg.StartsWith("--color=", StringComparison.Ordinal))
                return true;
            if (arg.StartsWith("--", StringComparison.Ordinal))
            {
                if (Settings.Command != "grep" && arg == "--zero")
                    disableImplicit = true;
                if (arg.IndexOf('=') < 0 && TakesLongValue(arg.Substring(2)))
                    i++;
            }
            else if (arg.Length > 1 && arg[0] == '-')
            {
                for (int j = 1; j < arg.Length; j++)
                {
                    if (Settings.Command != "grep" && arg[j] == 'f')
                        disableImplicit = true;
                    if (shortValues.IndexOf(arg[j]) >= 0)
                    {
                        if (j == arg.Length - 1)
                            i++;
                        break;
                    }
                }
            }
        }

        return false;
    }

    private static IntPtr DuplicateStandard(int kind)
    {
        IntPtr original = GetStdHandle(kind);
        if (original == IntPtr.Zero || original == new IntPtr(-1))
            return IntPtr.Zero;
        IntPtr copy;
        if (!DuplicateHandle(GetCurrentProcess(), original, GetCurrentProcess(), out copy, 0, true, 2))
            throw new Win32Exception();
        return copy;
    }

    private static int Run(string[] args)
    {
        string tail = RawTail(Marshal.PtrToStringUni(GetCommandLineW()));
        bool disabled;
        string added = "";
        if (!HasExplicitColor(args, out disabled))
        {
            uint consoleMode;
            bool terminal = GetConsoleMode(GetStdHandle(-11), out consoleMode);
            bool noColor = Settings.RespectNoColor && Environment.GetEnvironmentVariables().Contains("NO_COLOR");
            // Implicit policy is always terminal-sensitive. Only an explicit native
            // --color=always may force colors into redirected or captured output.
            added = terminal && !noColor && !disabled && Settings.Color != "never" ? " --color=auto" : " --color=never";
        }

        string paletteName = Settings.Command == "grep" ? "GREP_COLORS" : "LS_COLORS";
        if (Environment.GetEnvironmentVariable(paletteName) == null)
            Environment.SetEnvironmentVariable(paletteName, Settings.Palette);
        StartupInfoEx startup = new StartupInfoEx();
        startup.Info.Size = Marshal.SizeOf(typeof(StartupInfoEx));
        startup.Info.Flags = 0x100; // STARTF_USESTDHANDLES
        IntPtr handles = IntPtr.Zero;
        bool initialized = false;
        ProcessInfo child = new ProcessInfo();
        try
        {
            startup.Info.Input = DuplicateStandard(-10);
            startup.Info.Output = DuplicateStandard(-11);
            startup.Info.Error = DuplicateStandard(-12);
            IntPtr[] streams =
            {
                startup.Info.Input,
                startup.Info.Output,
                startup.Info.Error
            };
            int count = 0;
            foreach (IntPtr stream in streams)
                if (stream != IntPtr.Zero)
                    count++;
            if (count > 0)
            {
                IntPtr size = IntPtr.Zero;
                InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref size);
                startup.Attributes = Marshal.AllocHGlobal(size);
                if (!InitializeProcThreadAttributeList(startup.Attributes, 1, 0, ref size))
                    throw new Win32Exception();
                initialized = true;
                handles = Marshal.AllocHGlobal(count * IntPtr.Size);
                int index = 0;
                foreach (IntPtr stream in streams)
                    if (stream != IntPtr.Zero)
                        Marshal.WriteIntPtr(handles, index++ * IntPtr.Size, stream);
                if (!UpdateProcThreadAttribute(startup.Attributes, 0, new IntPtr(0x20002), handles, new IntPtr(count * IntPtr.Size), IntPtr.Zero, IntPtr.Zero))
                    throw new Win32Exception();
            }

            SetConsoleCtrlHandler(Handler, true); // Let the child receive Ctrl+C; wait for its status.
            StringBuilder command = new StringBuilder("\"" + Settings.Target + "\"" + added + tail);
            if (!CreateProcessW(Settings.Target, command, IntPtr.Zero, IntPtr.Zero, true, 0x80000, IntPtr.Zero, null, ref startup, out child))
                throw new Win32Exception();
            if (WaitForSingleObject(child.Process, UInt32.MaxValue) != 0)
                throw new Win32Exception();
            uint code;
            if (!GetExitCodeProcess(child.Process, out code))
                throw new Win32Exception();
            return unchecked((int)code);
        }
        finally
        {
            if (child.Thread != IntPtr.Zero)
                CloseHandle(child.Thread);
            if (child.Process != IntPtr.Zero)
                CloseHandle(child.Process);
            if (startup.Info.Input != IntPtr.Zero)
                CloseHandle(startup.Info.Input);
            if (startup.Info.Output != IntPtr.Zero)
                CloseHandle(startup.Info.Output);
            if (startup.Info.Error != IntPtr.Zero)
                CloseHandle(startup.Info.Error);
            if (initialized)
                DeleteProcThreadAttributeList(startup.Attributes);
            if (startup.Attributes != IntPtr.Zero)
                Marshal.FreeHGlobal(startup.Attributes);
            if (handles != IntPtr.Zero)
                Marshal.FreeHGlobal(handles);
        }
    }

    private static int Main(string[] args)
    {
        try
        {
            return Run(args);
        }
        catch (Exception error)
        {
            Console.Error.WriteLine("UnixPS " + Settings.Command + " launcher: " + error.Message);
            return 127;
        }
    }
}
