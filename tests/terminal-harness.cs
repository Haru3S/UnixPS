// SPDX-License-Identifier: GPL-3.0-or-later
// Real ConPTY controller for isolated watch resize/Q/Ctrl+C regression tests.
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading.Tasks;
using Microsoft.Win32.SafeHandles;

namespace UnixPSTest
{
    public sealed class TerminalHarness : IDisposable
    {
        [StructLayout(LayoutKind.Sequential)]
        struct Coord
        {
            public short X, Y;
            public Coord(short x, short y)
            {
                X = x;
                Y = y;
            }
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct Startup
        {
            public int Size;
            public string Reserved, Desktop, Title;
            public int X, Y, XSize, YSize, XCount, YCount, Fill, Flags;
            public short Show, ReservedSize;
            public IntPtr ReservedBytes, Input, Output, Error;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct StartupEx
        {
            public Startup Info;
            public IntPtr Attributes;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct ProcessInfo
        {
            public IntPtr Process, Thread;
            public uint ProcessId, ThreadId;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CreatePipe(out IntPtr read, out IntPtr write, IntPtr security, int size);
        [DllImport("kernel32.dll")]
        static extern int CreatePseudoConsole(Coord size, IntPtr input, IntPtr output, uint flags, out IntPtr console);
        [DllImport("kernel32.dll")]
        static extern int ResizePseudoConsole(IntPtr console, Coord size);
        [DllImport("kernel32.dll")]
        static extern void ClosePseudoConsole(IntPtr console);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attribute, IntPtr value, IntPtr size, IntPtr previous, IntPtr returned);
        [DllImport("kernel32.dll")]
        static extern void DeleteProcThreadAttributeList(IntPtr list);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool CreateProcessW(string image, StringBuilder command, IntPtr processSecurity, IntPtr threadSecurity, bool inherit, uint flags, IntPtr environment, string directory, ref StartupEx startup, out ProcessInfo info);
        [DllImport("kernel32.dll")]
        static extern bool CloseHandle(IntPtr handle);
        [DllImport("kernel32.dll")]
        static extern bool FreeConsole();
        [DllImport("kernel32.dll")]
        static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
        [DllImport("kernel32.dll")]
        static extern bool TerminateProcess(IntPtr process, uint code);
        IntPtr console, process;
        FileStream input;
        StreamReader reader;
        Task pump;
        StringBuilder output = new StringBuilder();
        public string Output
        {
            get
            {
                lock (output)
                    return output.ToString();
            }
        }

        public bool HasExited
        {
            get
            {
                return WaitForSingleObject(process, 0) == 0;
            }
        }

        static void Check(bool value)
        {
            if (!value)
                throw new Win32Exception(Marshal.GetLastWin32Error());
        }

        public TerminalHarness(string image, string arguments, string directory)
        {
            // This isolated controller needs no inherited console. Avoid inherited pipe
            // standard handles overriding the child's pseudoconsole on Windows.
            FreeConsole();
            IntPtr inRead = IntPtr.Zero, inWrite = IntPtr.Zero, outRead = IntPtr.Zero, outWrite = IntPtr.Zero, list = IntPtr.Zero;
            bool ready = false;
            ProcessInfo child = new ProcessInfo();
            try
            {
                Check(CreatePipe(out inRead, out inWrite, IntPtr.Zero, 0));
                Check(CreatePipe(out outRead, out outWrite, IntPtr.Zero, 0));
                int result = CreatePseudoConsole(new Coord(80, 24), inRead, outWrite, 0, out console);
                if (result != 0)
                    Marshal.ThrowExceptionForHR(result);
                IntPtr size = IntPtr.Zero;
                InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref size);
                list = Marshal.AllocHGlobal(size);
                Check(InitializeProcThreadAttributeList(list, 1, 0, ref size));
                ready = true;
                Check(UpdateProcThreadAttribute(list, 0, new IntPtr(0x20016), console, new IntPtr(IntPtr.Size), IntPtr.Zero, IntPtr.Zero));
                StartupEx startup = new StartupEx();
                startup.Info.Size = Marshal.SizeOf(typeof(StartupEx));
                startup.Attributes = list;
                Check(CreateProcessW(image, new StringBuilder("\"" + image + "\" " + arguments), IntPtr.Zero, IntPtr.Zero, false, 0x80000, IntPtr.Zero, directory, ref startup, out child));
                process = child.Process;
                input = new FileStream(new SafeFileHandle(inWrite, true), FileAccess.Write);
                inWrite = IntPtr.Zero;
                reader = new StreamReader(new FileStream(new SafeFileHandle(outRead, true), FileAccess.Read), Encoding.UTF8);
                outRead = IntPtr.Zero;
                pump = Task.Factory.StartNew(delegate
                {
                    try
                    {
                        char[] buffer = new char[4096];
                        int n;
                        while ((n = reader.Read(buffer, 0, buffer.Length)) > 0)
                        {
                            lock (output)
                                output.Append(buffer, 0, n);
                        }
                    }
                    catch (ObjectDisposedException)
                    {
                    }
                    catch (IOException)
                    {
                    }
                });
            }
            catch
            {
                Dispose();
                throw;
            }
            finally
            {
                if (child.Thread != IntPtr.Zero)
                    CloseHandle(child.Thread);
                foreach (IntPtr handle in new IntPtr[]
                {
                    inRead,
                    inWrite,
                    outRead,
                    outWrite
                }

                )
                    if (handle != IntPtr.Zero)
                        CloseHandle(handle);
                if (ready)
                    DeleteProcThreadAttributeList(list);
                if (list != IntPtr.Zero)
                    Marshal.FreeHGlobal(list);
            }
        }

        public void Send(string value)
        {
            byte[] data = Encoding.UTF8.GetBytes(value);
            input.Write(data, 0, data.Length);
            input.Flush();
        }

        public void Resize(short width, short height)
        {
            int result = ResizePseudoConsole(console, new Coord(width, height));
            if (result != 0)
                Marshal.ThrowExceptionForHR(result);
        }

        public void Dispose()
        {
            if (process != IntPtr.Zero && WaitForSingleObject(process, 0) != 0)
            {
                TerminateProcess(process, 130);
                WaitForSingleObject(process, 2000);
            }

            if (console != IntPtr.Zero)
            {
                ClosePseudoConsole(console);
                console = IntPtr.Zero;
            }

            if (input != null)
            {
                input.Dispose();
                input = null;
            }

            if (pump != null)
            {
                pump.Wait(2000);
                pump = null;
            }

            if (reader != null)
            {
                reader.Dispose();
                reader = null;
            }

            if (process != IntPtr.Zero)
            {
                CloseHandle(process);
                process = IntPtr.Zero;
            }
        }
    }
}
