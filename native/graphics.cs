// SPDX-License-Identifier: GPL-3.0-or-later
// DXGI 1.1 ABI; only shareable adapter specifications leave this helper.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace UnixPS
{
    public static class GraphicsInventory
    {
        public sealed class Adapter
        {
            public string Model;
            public ulong DedicatedVideoMemoryBytes, DedicatedSystemMemoryBytes, SharedSystemMemoryBytes;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct Description
        {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string Text;
            public uint Vendor, Device, Subsystem, Revision;
            public UIntPtr DedicatedVideo, DedicatedSystem, SharedSystem;
            public uint LuidLow;
            public int LuidHigh;
            public uint Flags;
        }

        [DllImport("dxgi.dll", ExactSpelling = true)]
        static extern int CreateDXGIFactory1(ref Guid iid, out IntPtr factory);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        delegate int Enumerate(IntPtr self, uint index, out IntPtr adapter);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        delegate int GetDescription(IntPtr self, out Description description);
        public static Adapter[] Read()
        {
            Guid iid = new Guid("770aae78-f26f-4dba-a829-253c83d1b387");
            IntPtr factory = IntPtr.Zero;
            List<Adapter> result = new List<Adapter>();
            try
            {
                Marshal.ThrowExceptionForHR(CreateDXGIFactory1(ref iid, out factory));
                // IUnknown (3), IDXGIObject (4), IDXGIFactory (5), then EnumAdapters1.
                IntPtr table = Marshal.ReadIntPtr(factory);
                Enumerate enumerate = (Enumerate)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(table, 12 * IntPtr.Size), typeof(Enumerate));
                for (uint index = 0;; index++)
                {
                    IntPtr adapter = IntPtr.Zero;
                    try
                    {
                        int status = enumerate(factory, index, out adapter);
                        if (status == unchecked((int)0x887a0002))
                            break;
                        Marshal.ThrowExceptionForHR(status);
                        // IUnknown (3), IDXGIObject (4), IDXGIAdapter (3), then GetDesc1.
                        GetDescription describe = (GetDescription)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(adapter), 10 * IntPtr.Size), typeof(GetDescription));
                        Description value;
                        Marshal.ThrowExceptionForHR(describe(adapter, out value));
                        if ((value.Flags & 2) != 0)
                            continue; // DXGI_ADAPTER_FLAG_SOFTWARE
                        result.Add(new Adapter { Model = value.Text, DedicatedVideoMemoryBytes = value.DedicatedVideo.ToUInt64(), DedicatedSystemMemoryBytes = value.DedicatedSystem.ToUInt64(), SharedSystemMemoryBytes = value.SharedSystem.ToUInt64() });
                    }
                    finally
                    {
                        if (adapter != IntPtr.Zero)
                            Marshal.Release(adapter);
                    }
                }
            }
            finally
            {
                if (factory != IntPtr.Zero)
                    Marshal.Release(factory);
            }

            return result.ToArray();
        }
    }
}
