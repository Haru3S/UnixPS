# SPDX-License-Identifier: GPL-3.0-or-later
# Optional read-only Windows provider validation; run in a normal local session.
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../UnixPS.psd1') -Force -NoClobber -DisableNameChecking
$os = Get-CimInstance Win32_OperatingSystem
$memory = UnixPS\free --json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or $memory[0].Total -ne ([double]$os.TotalVisibleMemorySize*1024)) {
    throw 'Physical memory total differs from CIM.'
}
if ($memory[0].Used+$memory[0].Available -ne $memory[0].Total) {
    throw 'Physical memory accounting is inconsistent.'
}
$pageTotal = 0.0
foreach ($page in @(Get-CimInstance Win32_PageFileUsage)) {
    $pageTotal += [double]$page.AllocatedBaseSize*1MB
}
if ($memory[1].Total -ne $pageTotal) {
    throw 'Pagefile allocation differs from CIM.'
}
'PASS: physical memory and pagefile accounting'
$cpus = @(Get-CimInstance Win32_Processor)
$cpu = UnixPS\lscpu --json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or @($cpu).Count -ne $cpus.Count) {
    throw 'CPU socket count differs from CIM.'
}
foreach ($socket in $cpus) {
    $row = @($cpu | Where-Object Socket -eq $socket.DeviceID)[0]
    if ($row.Cores -ne $socket.NumberOfCores -or $row.LogicalProcessors -ne $socket.NumberOfLogicalProcessors) {
        throw 'CPU topology differs from CIM.'
    }
}
'PASS: per-socket processor topology'
$disks = @(Get-Disk)
$storage = UnixPS\lsblk --json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or @($storage | Where-Object Type -eq disk).Count -ne $disks.Count) {
    throw 'Disk inventory differs from Storage.'
}
foreach ($disk in $disks) {
    $row = @($storage | Where-Object Id -eq $disk.Path)[0]
    if ($row.Size -ne $disk.Size) {
        throw 'Disk size differs from Storage.'
    }
    $partitions = @(Get-Partition -DiskNumber $disk.Number)
    if (@($storage | Where-Object Parent -eq $disk.Path).Count -ne $partitions.Count) {
        throw 'Partition association count differs from Storage.'
    }
}
'PASS: disk sizes and partition associations'
$windowsVolumes = @(Get-CimInstance Win32_Volume)
foreach ($partition in @($storage | Where-Object Type -eq partition)) {
    foreach ($path in $partition.AccessPaths) {
        $reported = @($windowsVolumes | Where-Object DeviceID -eq $path)
        if ($reported.Count -and $reported[0].FileSystem -and $partition.FileSystem -notmatch [regex]::Escape($reported[0].FileSystem)) {
            throw 'Partition filesystem differs from Windows volume metadata.'
        }
    }
    if ($partition.Mountpoint -match '\\\\\?\\Volume\{') {
        throw 'Default mountpoint contains a volume GUID path.'
    }
}
'PASS: reported volume filesystems and meaningful mountpoints'
$devices = @(Get-PnpDevice -PresentOnly)
foreach ($bus in @('USB', 'PCI')) {
    $result = & "UnixPS\ls$($bus.ToLowerInvariant())" --json | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) {
        throw "$bus inventory failed."
    }
    $expected = @($devices | Where-Object {
        $_.InstanceId.StartsWith("$bus\", [StringComparison]::OrdinalIgnoreCase)
    })
    if (@($result).Count -ne $expected.Count) {
        throw "$bus record count changed or differs from PnP."
    }
    "PASS: present $bus PnP records ($($expected.Count))"
}
'Live read-only validation completed.'
