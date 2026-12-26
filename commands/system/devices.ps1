# SPDX-License-Identifier: GPL-3.0-or-later
function Get-UnixPSDeviceProperties($Devices, [string[]]$Keys) {
    if (-not $Devices.Count) {
        return @{

        }
    }
    $values = @{

    }
    # Optional device properties can be missing or restricted independently of enumeration.
    foreach ($property in @(Get-PnpDeviceProperty -InstanceId @($Devices.InstanceId) -KeyName $Keys -ErrorAction SilentlyContinue)) {
        if ($property.Type -eq 'Empty' -or $null -eq $property.Data) {
            continue
        }
        if (-not $values.ContainsKey($property.InstanceId)) {
            $values[$property.InstanceId] = @{

            }
        }
        $values[$property.InstanceId][$property.KeyName] = $property.Data
    }
    $values
}
function Get-UnixPSDevices($Bus, $Tokens) {
    $spec = Get-UnixPSCommonOptions
    $spec['v'] = 'verbose'
    if ($Bus -eq 'USB') {
        $spec['all'] = 'all'
    }
    $p = Read-UnixPSArguments $Tokens $spec
    if ($p.Options['help']) {
        $extra = '    -v                 Extended Windows device properties'
        if ($Bus -eq 'USB') {
            $extra += "`n    --all              Include composite interface nodes in text"
        }
        Write-UnixPSHelp "ls$($Bus.ToLowerInvariant())" "Display present Windows $Bus PnP devices and hardware IDs." '[options]' $extra -Presentation
        return
    }
    Assert-UnixPSNoOperands $p
    $devices = @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object {
        $_.InstanceId.StartsWith("$Bus\", [StringComparison]::OrdinalIgnoreCase)
    } | Sort-Object InstanceId)
    $keys = if ($Bus -eq 'PCI') {
        @('DEVPKEY_Device_BusNumber', 'DEVPKEY_Device_Address', 'DEVPKEY_Device_LocationInfo')
    } else {
        @('DEVPKEY_Device_Parent')
    }
    $properties = @{

    }
    try {
        $properties = Get-UnixPSDeviceProperties $devices $keys
    } catch {
        if ($p.Options['verbose']) {
            Write-Warning "UnixPS: optional PnP properties unavailable: $($_.Exception.Message)"
        }
    }
    $rows = @(foreach ($device in $devices) {
        $id = $device.InstanceId
        $vendor = $null
        $product = $null
        $interface = $false
        $parent = $null
        if ($Bus -eq 'USB' -and $id -match '^USB\\VID_([0-9A-F]{4})&PID_([0-9A-F]{4})(?:&MI_([0-9A-F]{2}))?') {
            $vendor = $matches[1].ToLowerInvariant()
            $product = $matches[2].ToLowerInvariant()
            $interface = [bool]$matches[3]
        }
        elseif ($Bus -eq 'PCI' -and $id -match '^PCI\\VEN_([0-9A-F]{4})&DEV_([0-9A-F]{4})') {
            $vendor = $matches[1].ToLowerInvariant()
            $product = $matches[2].ToLowerInvariant()
        }
        $values = if ($properties.ContainsKey($id)) {
            $properties[$id]
        } else {
            @{

            }
        }
        $address = $null
        $busNumber = $null
        $deviceNumber = $null
        $functionNumber = $null
        if ($Bus -eq 'USB') {
            $parent = $values['DEVPKEY_Device_Parent']
        }
        elseif ($values.ContainsKey('DEVPKEY_Device_BusNumber') -and $values.ContainsKey('DEVPKEY_Device_Address')) {
            $raw = [long]$values['DEVPKEY_Device_Address']
            $number = [long]$values['DEVPKEY_Device_BusNumber']
            $dev = $raw -shr 16
            $func = $raw -band 65535
            if ($number -ge 0 -and $number -le 255 -and $dev -ge 0 -and $dev -le 31 -and $func -le 7) {
                $busNumber = $number
                $deviceNumber = $dev
                $functionNumber = $func
                $address = '{0:x2}:{1:x2}.{2:x1}' -f $number, $dev, $func
            }
        }
        $hardwareId = if ($vendor -and $product) {
            "${vendor}:$product"
        } else {
            ''
        }
        [pscustomobject]@{
            Id = $hardwareId
            VendorId = $vendor
            ProductId = if ($Bus -eq 'USB') {
                $product
            } else {
                $null
            }
            DeviceId = if ($Bus -eq 'PCI') {
                $product
            } else {
                $null
            }
            Address = $address
            BusNumber = $busNumber
            DeviceNumber = $deviceNumber
            FunctionNumber = $functionNumber
            Segment = $null
            LocationInfo = $values['DEVPKEY_Device_LocationInfo']
            Name = $device.FriendlyName
            InstanceId = $id
            ParentId = $parent
            IsInterface = $interface
            Class = $device.Class
            Status = $device.Status
        }
    })
    if ($Bus -eq 'PCI') {
        $rows = @($rows | Sort-Object @{
            Expression = {
                $null -eq $_.BusNumber
            }
        }, BusNumber, DeviceNumber, FunctionNumber, InstanceId)
    }
    if ($p.Options['json']) {
        Write-UnixPSData $rows @() $p.Options
        return
    }
    $verbose = $p.Options['verbose'] -or $script:Config.Appearance.Verbose
    if ($Bus -eq 'USB' -and -not $p.Options['all'] -and -not $verbose) {
        $allIds = @($rows | ForEach-Object {
            $_.InstanceId
        })
        $rows = @($rows | Where-Object {
            -not ($_.IsInterface -and $_.ParentId -and $_.ParentId -in $allIds)
        })
    }
    $columns = if ($Bus -eq 'PCI') {
        @('Address', 'Id', 'Name')
    } else {
        @('Id', 'Name')
    }
    if ($verbose) {
        $columns += @('Class', 'Status', 'InstanceId')
        if ($Bus -eq 'USB') {
            $columns += 'ParentId'
        } else {
            $columns += 'LocationInfo'
        }
    }
    Write-UnixPSData $rows $columns $p.Options -Roles @{
        Id = 'Reference'
        Address = 'Numeric'
        Name = 'Primary'
        InstanceId = 'Reference'
        ParentId = 'Reference'
        Status = 'Success'
    }
}
function lsusb {
    $tokens = $args
    Invoke-UnixPSCommand 'lsusb' -Invocation $MyInvocation -Body {
        Get-UnixPSDevices 'USB' $tokens
    }
}
function lspci {
    $tokens = $args
    Invoke-UnixPSCommand 'lspci' -Invocation $MyInvocation -Body {
        Get-UnixPSDevices 'PCI' $tokens
    }
}
