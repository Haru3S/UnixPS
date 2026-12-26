# SPDX-License-Identifier: GPL-3.0-or-later
function lsblk {
    $tokens = $args
    Invoke-UnixPSCommand 'lsblk' -Invocation $MyInvocation -Body {
        $spec = Get-UnixPSCommonOptions
        foreach ($entry in @{
            f = 'fs'
            fs = 'fs'
            b = 'bytes'
            bytes = 'bytes'
            J = 'json'
            l = 'list'
            list = 'list'
            o = 'output:'
            output = 'output:'
            p = 'paths'
            paths = 'paths'
        }.GetEnumerator()) {
            $spec[$entry.Key] = $entry.Value
        }
        $p = Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) {
            Write-UnixPSHelp 'lsblk' 'Display Windows disks, partitions, and associated volumes.' '[options]' "    -f, --fs           Filesystem, label, size, and mountpoints`n    -b, --bytes        Sizes in bytes`n    -l, --list         Flat list`n    -p, --paths        Full Windows IDs in NAME`n    -o, --output LIST  NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINTS,MODEL`n    -J, --json         Complete Windows identifiers and access paths" -Presentation
            return
        }
        Assert-UnixPSNoOperands $p
        $map = @{
            NAME = 'Name'
            SIZE = 'Size'
            TYPE = 'Type'
            FSTYPE = 'FileSystem'
            LABEL = 'Label'
            MOUNTPOINTS = 'Mountpoint'
            MOUNTPOINT = 'Mountpoint'
            MODEL = 'Model'
        }
        $columns = @('Name', 'Size', 'Type', 'Mountpoint')
        if ($p.Options['fs']) {
            $columns = @('Name', 'FileSystem', 'Label', 'Size', 'Mountpoint')
        }
        if ($p.Options['output']) {
            $columns = @(foreach ($name in $p.Options['output'].Split(',')) {
                if (-not $map.ContainsKey($name)) {
                    throw "unsupported output column '$name'"
                }
                $map[$name]
            })
            if (@($columns | Select-Object -Unique).Count -ne $columns.Count) {
                throw 'duplicate output columns are unsupported'
            }
        }
        # Win32_Volume exposes unmounted EFI filesystems that Storage may omit.
        # Match exact Windows access paths; never infer FAT32 from partition type.
        $fallback = @()
        $fallbackError = $null
        try {
            $fallback = @(Get-UnixPSCim 'Win32_Volume')
        } catch {
            $fallbackError = $_.Exception.Message
        }
        $rows = @(foreach ($disk in @(Get-Disk -ErrorAction Stop | Sort-Object Number)) {
            [pscustomobject]@{
                Name = "Disk $($disk.Number)"
                Id = $disk.Path
                Parent = $null
                Size = [double]$disk.Size
                Type = 'disk'
                FileSystem = ''
                Label = ''
                Mountpoint = ''
                AccessPaths = @()
                VolumeId = @()
                GptType = $null
                PartitionType = $null
                Model = $disk.FriendlyName
            }
            foreach ($part in @(Get-Partition -DiskNumber $disk.Number -ErrorAction Stop | Sort-Object PartitionNumber)) {
                # A partition need not expose a volume. Keep its disk/partition
                # data and exact-path CIM fallback when optional volume lookup fails.
                $volumes = @()
                try {
                    $volumes = @(Get-Volume -Partition $part -ErrorAction Stop)
                } catch {
                    Write-Verbose 'UnixPS: optional partition volume metadata unavailable.'
                }
                $paths = @($part.AccessPaths | Where-Object {
                    $_
                })
                $matched = @($fallback | Where-Object {
                    $_.DeviceID -in $paths
                })
                $fs = (@($volumes | ForEach-Object {
                    Get-UnixPSProperty $_ 'FileSystemType'
                } | Where-Object {
                    $_ -and $_ -ne 'Unknown'
                }) | Select-Object -Unique) -join ','
                if (-not $fs) {
                    $fs = (@($matched | ForEach-Object {
                        $_.FileSystem
                    } | Where-Object {
                        $_
                    }) | Select-Object -Unique) -join ','
                }
                $label = (@($volumes | ForEach-Object {
                    Get-UnixPSProperty $_ 'FileSystemLabel'
                } | Where-Object {
                    $_
                }) | Select-Object -Unique) -join ','
                if (-not $label) {
                    $label = (@($matched | ForEach-Object {
                        $_.Label
                    } | Where-Object {
                        $_
                    }) | Select-Object -Unique) -join ','
                }
                $mounts = @($paths | Where-Object {
                    $_ -notmatch '^\\\\\?\\Volume\{'
                })
                [pscustomobject]@{
                    Name = "Partition $($part.PartitionNumber)"
                    Id = $part.DiskId+':'+$part.PartitionNumber
                    Parent = $disk.Path
                    Size = [double]$part.Size
                    Type = 'partition'
                    FileSystem = $fs
                    Label = $label
                    Mountpoint = ($mounts -join ', ')
                    AccessPaths = $paths
                    VolumeId = @($paths | Where-Object {
                        $_ -match '^\\\\\?\\Volume\{'
                    })
                    GptType = Get-UnixPSProperty $part 'GptType'
                    PartitionType = Get-UnixPSProperty $part 'Type'
                    Model = ''
                }
            }
        })
        if ($fallbackError -and ($p.Options['verbose'] -or $script:Config.Appearance.Verbose)) {
            Write-Warning "UnixPS: optional unmounted-volume metadata unavailable: $fallbackError"
        }
        if ($p.Options['json']) {
            Write-UnixPSData $rows @() $p.Options
            return
        }
        $verbose = $p.Options['verbose'] -or $script:Config.Appearance.Verbose
        if ($verbose -and -not $p.Options['output']) {
            $columns += @('Model', 'Id', 'AccessPaths')
        }
        for ($i = 0;$i -lt $rows.Count;$i++) {
            if (-not $p.Options['bytes']) {
                $rows[$i].Size = ConvertTo-UnixPSBytes $rows[$i].Size
            }
            if ($p.Options['paths']) {
                $rows[$i].Name = $rows[$i].Id
            }
            if ($rows[$i].Parent -and -not $p.Options['list']) {
                $last = ($i -eq $rows.Count-1 -or $rows[$i+1].Type -eq 'disk')
                $rows[$i].Name = Format-UnixPSTreeName $rows[$i].Name $last
            }
        }
        Write-UnixPSData $rows $columns $p.Options @('Size') -Labels @{
            FileSystem = 'FSTYPE'
            Mountpoint = 'MOUNTPOINTS'
        } -Roles @{
            Name = 'Primary'
            Id = 'Reference'
            Mountpoint = 'Reference'
            FileSystem = 'Success'
        }
    }
}
