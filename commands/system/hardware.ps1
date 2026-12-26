function lscpu {
    $tokens=$args
    Invoke-UnixPSCommand 'lscpu' {
        $spec=Get-UnixPSCommonOptions; $spec['J']='json'; $spec['json']='json'
        $p=Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) { Write-UnixPSHelp 'lscpu' 'Display Windows processor inventory and per-socket topology.' '[options]' '    -J, --json         JSON output' -Presentation; return }
        Assert-UnixPSNoOperands $p
        $rows=@(foreach($cpu in @(Get-UnixPSCim 'Win32_Processor')) {
            $architecture=switch ([int]$cpu.Architecture) { 0 {'x86'} 5 {'ARM'} 6 {'IA64'} 9 {'x64'} 12 {'ARM64'} default { "Windows architecture $($cpu.Architecture)" } }
            [pscustomobject]@{ Socket=$cpu.DeviceID; Architecture=$architecture; Manufacturer=$cpu.Manufacturer; Model=$cpu.Name.Trim(); Cores=$cpu.NumberOfCores; LogicalProcessors=$cpu.NumberOfLogicalProcessors; MaxClockMHz=$cpu.MaxClockSpeed }
        })
        if (-not $p.Options['json'] -and -not $p.Options['verbose'] -and -not $script:Config.Appearance.Verbose) { $rows=@($rows | Select-Object Socket,Architecture,Manufacturer,Model,Cores,LogicalProcessors) }
        Write-UnixPSData $rows @() $p.Options -KeyValue
    }
}
function lsblk {
    $tokens=$args
    Invoke-UnixPSCommand 'lsblk' {
        $spec=Get-UnixPSCommonOptions; $spec['f']='fs'; $spec['fs']='fs'; $spec['b']='bytes'; $spec['bytes']='bytes'; $spec['J']='json'; $spec['l']='list'; $spec['list']='list'
        $p=Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) { Write-UnixPSHelp 'lsblk' 'Display Windows disks, partitions, and associated volumes.' '[options]' "    -f, --fs           Filesystem and access paths`n    -b, --bytes        Sizes in bytes`n    -l, --list         Flat list`n    -J, --json         JSON with parent identifiers" -Presentation; return }
        Assert-UnixPSNoOperands $p
        $rows=@(foreach($disk in @(Get-Disk -ErrorAction Stop | Sort-Object Number)) {
            [pscustomobject]@{ Name="Disk $($disk.Number)"; Id=$disk.Path; Parent=$null; Size=[double]$disk.Size; Type='disk'; FileSystem=''; Mountpoint=''; Model=$disk.FriendlyName }
            $parts=@(Get-Partition -DiskNumber $disk.Number -ErrorAction Stop | Sort-Object PartitionNumber)
            foreach($part in $parts) {
                $volumes=@(Get-Volume -Partition $part -ErrorAction Stop)
                $fs=($volumes | ForEach-Object { $_.FileSystemType }) -join ','
                [pscustomobject]@{ Name="Partition $($part.PartitionNumber)"; Id=$part.DiskId+':'+$part.PartitionNumber; Parent=$disk.Path; Size=[double]$part.Size; Type='partition'; FileSystem=$fs; Mountpoint=($part.AccessPaths -join ','); Model='' }
            }
        })
        if ($p.Options['json']) { Write-UnixPSData $rows @() $p.Options; return }
        for($i=0;$i -lt $rows.Count;$i++) {
            if (-not $p.Options['bytes']) { $rows[$i].Size=ConvertTo-UnixPSBytes $rows[$i].Size }
            if ($rows[$i].Parent -and -not $p.Options['list']) { $last=($i -eq $rows.Count-1 -or $rows[$i+1].Type -eq 'disk'); $rows[$i].Name=Format-UnixPSTreeName $rows[$i].Name $last }
        }
        $columns=@('Name','Size','Type'); if ($p.Options['fs']) { $columns+=@('FileSystem','Mountpoint') }; if ($p.Options['verbose'] -or $script:Config.Appearance.Verbose) { $columns+='Model' }
        Write-UnixPSData $rows $columns $p.Options @('Size')
    }
}
function Get-UnixPSDevices($Bus, $Tokens) {
    $spec=Get-UnixPSCommonOptions; $spec['v']='verbose'
    $p=Read-UnixPSArguments $Tokens $spec
    if ($p.Options['help']) { Write-UnixPSHelp "ls$($Bus.ToLowerInvariant())" "Display present Windows $Bus PnP device inventory." '[options]' '    -v                 Include Windows PnP class and status' -Presentation; return }
    Assert-UnixPSNoOperands $p
    $rows=@(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { $_.InstanceId.StartsWith("$Bus\",[StringComparison]::OrdinalIgnoreCase) } | Sort-Object InstanceId | ForEach-Object {
        [pscustomobject]@{ InstanceId=$_.InstanceId; Name=$_.FriendlyName; Class=$_.Class; Status=$_.Status }
    })
    $columns=@('InstanceId','Name'); if ($p.Options['verbose'] -or $script:Config.Appearance.Verbose) { $columns+=@('Class','Status') }
    Write-UnixPSData $rows $columns $p.Options
}
function lsusb { $tokens=$args; Invoke-UnixPSCommand 'lsusb' { Get-UnixPSDevices 'USB' $tokens } }
function lspci { $tokens=$args; Invoke-UnixPSCommand 'lspci' { Get-UnixPSDevices 'PCI' $tokens } }
