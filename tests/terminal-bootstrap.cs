// SPDX-License-Identifier: GPL-3.0-or-later
// ConPTY test client: replace redirected parent standard handles before starting a host.
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

class TerminalBootstrap
{
    [StructLayout(LayoutKind.Sequential)]
    struct Security
    {
        public int Size;
        public IntPtr Descriptor;
        [MarshalAs(UnmanagedType.Bool)]
        public bool Inherit;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateFileW(string name, uint access, uint share, ref Security security, uint creation, uint flags, IntPtr template);
    [DllImport("kernel32.dll")]
    static extern bool SetStdHandle(int id, IntPtr handle);
    static string Quote(string value)
    {
        StringBuilder text = new StringBuilder("\"");
        int slash = 0;
        foreach (char c in value)
        {
            if (c == '\\')
            {
                slash++;
                continue;
            }

            if (c == '"')
            {
                text.Append('\\', slash * 2 + 1);
                text.Append(c);
            }
            else
            {
                text.Append('\\', slash);
                text.Append(c);
            }

            slash = 0;
        }

        text.Append('\\', slash * 2);
        text.Append('"');
        return text.ToString();
    }

    static int Main(string[] args)
    {
        Security security = new Security();
        security.Size = Marshal.SizeOf(typeof(Security));
        security.Inherit = true;
        IntPtr input = CreateFileW("CONIN$", 0xc0000000, 3, ref security, 3, 0, IntPtr.Zero);
        IntPtr output = CreateFileW("CONOUT$", 0xc0000000, 3, ref security, 3, 0, IntPtr.Zero);
        if (input == new IntPtr(-1) || output == new IntPtr(-1))
            return 125;
        SetStdHandle(-10, input);
        SetStdHandle(-11, output);
        SetStdHandle(-12, output);
        Console.CancelKeyPress += delegate (object sender, ConsoleCancelEventArgs e)
        {
            e.Cancel = true;
        };
        StringBuilder arguments = new StringBuilder();
        for (int i = 1; i < args.Length; i++)
        {
            if (i > 1)
                arguments.Append(' ');
            arguments.Append(Quote(args[i]));
        }

        ProcessStartInfo start = new ProcessStartInfo(args[0], arguments.ToString());
        start.UseShellExecute = false;
        using (Process child = Process.Start(start))
        {
            child.WaitForExit();
            return child.ExitCode;
        }
    }
}
