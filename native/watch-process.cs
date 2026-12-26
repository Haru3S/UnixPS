// SPDX-License-Identifier: GPL-3.0-or-later
// A watch snapshot owns exactly the suspended-created process and its job descendants.
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading.Tasks;
using Microsoft.Win32.SafeHandles;

namespace UnixPS
{
    public sealed class WatchProcess : IDisposable
    {
        [StructLayout(LayoutKind.Sequential)]
        struct Security
        {
            public int Size;
            public IntPtr Descriptor;
            [MarshalAs(UnmanagedType.Bool)]
            public bool Inherit;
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

        [StructLayout(LayoutKind.Sequential)]
        struct BasicLimit
        {
            public long ProcessTime, JobTime;
            public uint Flags;
            public UIntPtr MinWorking, MaxWorking;
            public uint ActiveProcess;
            public UIntPtr Affinity;
            public uint Priority, Scheduling;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct IoCounters
        {
            public ulong Read, Write, Other, ReadBytes, WriteBytes, OtherBytes;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct ExtendedLimit
        {
            public BasicLimit Basic;
            public IoCounters Io;
            public UIntPtr ProcessMemory, JobMemory, PeakProcess, PeakJob;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CreatePipe(out IntPtr read, out IntPtr write, ref Security security, int size);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool SetHandleInformation(IntPtr handle, uint mask, uint flags);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern IntPtr CreateFileW(string name, uint access, uint share, ref Security security, uint creation, uint flags, IntPtr template);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern IntPtr CreateJobObjectW(IntPtr attributes, string name);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool SetInformationJobObject(IntPtr job, int kind, ref ExtendedLimit value, int length);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attribute, IntPtr value, IntPtr size, IntPtr previous, IntPtr returned);
        [DllImport("kernel32.dll")]
        static extern void DeleteProcThreadAttributeList(IntPtr list);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool CreateProcessW(string image, StringBuilder command, IntPtr processSecurity, IntPtr threadSecurity, bool inherit, uint flags, IntPtr environment, string directory, ref StartupEx startup, out ProcessInfo info);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern uint ResumeThread(IntPtr thread);
        [DllImport("kernel32.dll")]
        static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
        [DllImport("kernel32.dll")]
        static extern bool GetExitCodeProcess(IntPtr process, out uint code);
        [DllImport("kernel32.dll")]
        static extern bool TerminateProcess(IntPtr process, uint code);
        [DllImport("kernel32.dll")]
        static extern bool CloseHandle(IntPtr handle);
        IntPtr process, job;
        StreamReader reader;
        Task<string> text;
        bool disposed;
        public int Id { get; private set; }

        public bool IsCompleted
        {
            get
            {
                return process != IntPtr.Zero && WaitForSingleObject(process, 0) == 0;
            }
        }

        public int ExitCode
        {
            get
            {
                uint code;
                if (!GetExitCodeProcess(process, out code))
                    throw new Win32Exception();
                return unchecked((int)code);
            }
        }

        static void Check(bool value)
        {
            if (!value)
                throw new Win32Exception(Marshal.GetLastWin32Error());
        }

        static string Quote(string value)
        {
            if (value == null)
                value = "";
            if (value.IndexOf('\0') >= 0)
                throw new ArgumentException("Native arguments cannot contain NUL.");
            StringBuilder result = new StringBuilder("\"");
            int slash = 0;
            foreach (char c in value)
            {
                if (c == '\\')
                {
                    slash++;
                    continue;
                }

                if (c == '\"')
                {
                    result.Append('\\', slash * 2 + 1);
                    result.Append(c);
                }
                else
                {
                    result.Append('\\', slash);
                    result.Append(c);
                }

                slash = 0;
            }

            result.Append('\\', slash * 2);
            result.Append('"');
            return result.ToString();
        }

        public WatchProcess(string image, string[] args, string directory)
        {
            IntPtr read = IntPtr.Zero, write = IntPtr.Zero, input = IntPtr.Zero, list = IntPtr.Zero, handles = IntPtr.Zero;
            ProcessInfo child = new ProcessInfo();
            bool listReady = false;
            try
            {
                Security security = new Security();
                security.Size = Marshal.SizeOf(typeof(Security));
                security.Inherit = true;
                Check(CreatePipe(out read, out write, ref security, 0));
                Check(SetHandleInformation(read, 1, 0));
                input = CreateFileW("NUL", 0x80000000, 3, ref security, 3, 0, IntPtr.Zero);
                if (input == new IntPtr(-1))
                    throw new Win32Exception();
                job = CreateJobObjectW(IntPtr.Zero, null);
                if (job == IntPtr.Zero)
                    throw new Win32Exception();
                ExtendedLimit limits = new ExtendedLimit();
                limits.Basic.Flags = 0x2000;
                Check(SetInformationJobObject(job, 9, ref limits, Marshal.SizeOf(typeof(ExtendedLimit))));
                IntPtr size = IntPtr.Zero;
                InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref size);
                list = Marshal.AllocHGlobal(size);
                Check(InitializeProcThreadAttributeList(list, 1, 0, ref size));
                listReady = true;
                handles = Marshal.AllocHGlobal(IntPtr.Size * 2);
                Marshal.WriteIntPtr(handles, 0, input);
                Marshal.WriteIntPtr(handles, IntPtr.Size, write);
                Check(UpdateProcThreadAttribute(list, 0, new IntPtr(0x20002), handles, new IntPtr(IntPtr.Size * 2), IntPtr.Zero, IntPtr.Zero));
                StartupEx startup = new StartupEx();
                startup.Info.Size = Marshal.SizeOf(typeof(StartupEx));
                startup.Info.Flags = 0x100;
                startup.Info.Input = input;
                startup.Info.Output = write;
                startup.Info.Error = write;
                startup.Attributes = list;
                StringBuilder command = new StringBuilder(Quote(image));
                foreach (string arg in args)
                    command.Append(" " + Quote(arg));
                Check(CreateProcessW(image, command, IntPtr.Zero, IntPtr.Zero, true, 0x08080004, IntPtr.Zero, directory, ref startup, out child));
                process = child.Process;
                Id = unchecked((int)child.ProcessId);
            // The child is still suspended: it cannot create descendants before
            // ownership is established. Closing this job kills only this snapshot.
            Check(AssignProcessToJobObject(job, process));
                if (ResumeThread(child.Thread) == 0xffffffff)
                    throw new Win32Exception();
                reader = new StreamReader(new FileStream(new SafeFileHandle(read, true), FileAccess.Read), Console.OutputEncoding, true);
                read = IntPtr.Zero;
                text = reader.ReadToEndAsync();
            }
            catch
            {
                if (child.Process != IntPtr.Zero)
                    TerminateProcess(child.Process, 130);
                Dispose();
                throw;
            }
            finally
            {
                if (child.Thread != IntPtr.Zero)
                    CloseHandle(child.Thread);
                if (read != IntPtr.Zero)
                    CloseHandle(read);
                if (write != IntPtr.Zero)
                    CloseHandle(write);
                if (input != IntPtr.Zero && input != new IntPtr(-1))
                    CloseHandle(input);
                if (listReady)
                    DeleteProcThreadAttributeList(list);
                if (list != IntPtr.Zero)
                    Marshal.FreeHGlobal(list);
                if (handles != IntPtr.Zero)
                    Marshal.FreeHGlobal(handles);
            }
        }

        public string Finish()
        {
            if (!IsCompleted)
                throw new InvalidOperationException("Snapshot is still running.");
            // Descendants belong to this snapshot, including ones that outlive their parent.
            if (job != IntPtr.Zero)
            {
                CloseHandle(job);
                job = IntPtr.Zero;
            }

            if (!text.Wait(2000))
                throw new IOException("Snapshot output did not close.");
            return text.Result;
        }

        public void Dispose()
        {
            if (disposed)
                return;
            disposed = true;
            if (job != IntPtr.Zero)
            {
                CloseHandle(job);
                job = IntPtr.Zero;
            }

            if (process != IntPtr.Zero)
            {
                WaitForSingleObject(process, 2000);
                CloseHandle(process);
                process = IntPtr.Zero;
            }

            if (reader != null)
            {
                reader.Dispose();
                reader = null;
            }
        }
    }
}
