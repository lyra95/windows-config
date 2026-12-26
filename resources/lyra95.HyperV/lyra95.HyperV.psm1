Set-StrictMode -Version Latest

$labName = 'windows-config-e2e'
$store = 'D:\windows-config-e2e'
$runtime = 'E:\windows-config-e2e'
$parent = "$store\Windows11.vhdx"
$child = "$runtime\Windows11-diff.vhdx"
$media = "$store\iso\Windows11.iso"
$owner = "$store\owner.json"

function Get-LabState {
    $ErrorActionPreference = 'Stop'
    foreach ($path in @($store, $runtime, "$runtime\$labName", "$runtime\Virtual Machines", "$runtime\$labName\Virtual Machines", "$store\iso", $parent, $child, $media, $owner)) {
        if ((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Unexpected link: $path"
        }
    }
    $machines = @(Get-VM | Where-Object Name -EQ $labName)
    if ($machines.Count -gt 1) {
        throw 'Duplicate VM name'
    }
    if (!(Test-Path -LiteralPath $owner)) {
        if ($machines.Count -or (Test-Path -LiteralPath $parent) -or (Test-Path -LiteralPath $child)) {
            throw 'Unmanaged VM or disk already exists'
        }
        return 'Purged'
    }
    $record = Get-Content -LiteralPath $owner -Raw | ConvertFrom-Json
    if (!$record.DiskId -or (Get-VHD -Path $parent).DiskIdentifier -ne $record.DiskId) {
        throw 'Parent disk identity mismatch'
    }
    $hasChild = Test-Path -LiteralPath $child
    if ($hasChild -and (!$record.ChildId -or (Get-VHD -Path $child).DiskIdentifier -ne $record.ChildId -or (Get-VHD -Path $child).ParentPath -ne $parent)) {
        throw 'Child disk identity mismatch'
    }
    if (!$machines.Count) {
        if ($hasChild) {
            return 'Incomplete'
        }
        return 'Absent'
    }
    $vm = $machines[0]
    $disks = @(Get-VMHardDiskDrive -VM $vm)
    $expected = if ($hasChild) {
        $child
    }
    else {
        $parent
    }
    if ($vm.Id.ToString() -ne $record.VmId -or $vm.Path.TrimEnd('\') -notin $runtime, (Join-Path $runtime $labName) -or
        $disks.Count -ne 1 -or $disks[0].Path -ne $expected -or (Get-VMSnapshot -VM $vm)) {
        throw 'Unexpected VM identity, path, disk or checkpoint'
    }
    if ($hasChild) {
        return 'Child'
    }
    return 'Base'
}

function Remove-LabMachine {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    if (!$PSCmdlet.ShouldProcess($labName, 'Remove-LabMachine')) {
        return
    }
    $ErrorActionPreference = 'Stop'
    $vm = Get-VM -Name $labName
    if ($vm.Id.ToString() -ne (Get-Content -LiteralPath $owner -Raw | ConvertFrom-Json).VmId -or $vm.State -ne 'Off') {
        throw 'Expected the managed VM in Off state'
    }
    Remove-VM -VM $vm -Force
}

function New-LabMachine {
    [CmdletBinding(SupportsShouldProcess)]
    param($Record, [string]$Disk)
    if (!$PSCmdlet.ShouldProcess($labName, 'New-LabMachine')) {
        return
    }
    $ErrorActionPreference = 'Stop'
    [void][IO.Directory]::CreateDirectory($runtime)
    $switch = Get-VMSwitch -Id 'c08cb7b8-9b3c-408e-8e30-5e16a3aeb444'
    $vm = New-VM -Name $labName -Path $runtime -Generation 2 -MemoryStartupBytes 8GB -VHDPath $Disk -SwitchName $switch.Name
    $Record.VmId = $vm.Id.ToString()
    $Record | ConvertTo-Json | Set-Content -LiteralPath $owner
    Set-VM -VM $vm -AutomaticCheckpointsEnabled $false -CheckpointType Disabled -AutomaticStartAction Nothing -SnapshotFileLocation $runtime -SmartPagingFilePath $runtime
    Set-VMProcessor -VMName $labName -Count 4 -ExposeVirtualizationExtensions $true
    Set-VMKeyProtector -VMName $labName -NewLocalKeyProtector
    Enable-VMTPM -VMName $labName
    Set-VMFirmware -VMName $labName -EnableSecureBoot On
}

function Set-LabStage {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Stage)
    if (!$PSCmdlet.ShouldProcess($labName, 'Set-LabStage')) {
        return
    }
    $ErrorActionPreference = 'Stop'
    $current = Get-LabState
    if ($Stage -eq 'Base' -and $current -eq 'Purged') {
        foreach ($dir in @($store, $runtime, "$store\iso")) {
            [void][IO.Directory]::CreateDirectory($dir)
        }
        $null = New-VHD -Path $parent -Dynamic -SizeBytes 80GB
        $disk = Get-VHD -Path $parent
        $record = [pscustomobject]@{ DiskId = $disk.DiskIdentifier.ToString(); ChildId = ''; VmId = '' }
        $record | ConvertTo-Json | Out-File -LiteralPath $owner -NoClobber
        $current = 'Absent'
    }
    if ($Stage -eq 'Base' -and $current -eq 'Absent' -and !(Get-Item -LiteralPath $parent).IsReadOnly) {
        $record = Get-Content -LiteralPath $owner -Raw | ConvertFrom-Json
        New-LabMachine $record $parent
        $current = 'Base'
    }
    if ($Stage -eq 'Base') {
        if ($current -ne 'Base') {
            throw 'Refusing to reopen a sealed parent'
        }
        if ((Test-Path -LiteralPath $media) -and !(Get-VMDvdDrive -VMName $labName)) {
            $dvd = Add-VMDvdDrive -VMName $labName -Path $media -Passthru
            Set-VMFirmware -VMName $labName -FirstBootDevice $dvd
        }
        return
    }
    if ($Stage -eq 'Child' -and $current -ne 'Child') {
        if ($current -notin 'Base', 'Absent') {
            throw 'Run e2e-base and install Windows first'
        }
        if ((Get-Item -LiteralPath $parent).Length -lt 4GB) {
            throw 'Parent disk looks empty'
        }
        if ((Get-PSDrive E).Free -lt 10GB) {
            throw 'Insufficient space on E:'
        }
        if ($current -eq 'Base') {
            Remove-LabMachine
        }
        (Get-Item -LiteralPath $parent).IsReadOnly = $true
        $record = Get-Content -LiteralPath $owner -Raw | ConvertFrom-Json
        [void][IO.Directory]::CreateDirectory($runtime)
        $null = New-VHD -Path $child -ParentPath $parent -Differencing
        $disk = Get-VHD -Path $child
        $record.ChildId = $disk.DiskIdentifier.ToString()
        $record | ConvertTo-Json | Set-Content -LiteralPath $owner
        New-LabMachine $record $child
        return
    }
    if ($Stage -notin 'Absent', 'Purged' -or $current -eq 'Purged') {
        return
    }
    if ($current -eq 'Base' -and $Stage -eq 'Absent') {
        throw 'Finish installation and run e2e-create first'
    }
    if ($current -in 'Base', 'Child') {
        Remove-LabMachine
    }
    if (Test-Path -LiteralPath $child) {
        Remove-Item -LiteralPath $child -Force
    }
    if ($Stage -eq 'Purged') {
        Remove-Item -LiteralPath $parent -Force
        Remove-Item -LiteralPath $owner
    }
    # 사용자 ISO와 알 수 없는 파일은 보존한다.
    foreach ($dir in @("$runtime\$labName\Virtual Machines", "$runtime\$labName\Snapshots", "$runtime\$labName", "$runtime\Virtual Machines", "$runtime\Snapshots", $runtime, "$store\iso", $store)) {
        if ([IO.Directory]::Exists($dir) -and !(Get-ChildItem -LiteralPath $dir -Force)) {
            [IO.Directory]::Delete($dir)
        }
    }
}

[DscResource()]
class LabMachine {
    [DscProperty(Key)]
    [string]$Stage

    [LabMachine] Get() {
        $result = [LabMachine]::new()
        $result.Stage = Get-LabState
        return $result
    }

    [bool] Test() {
        $current = $this.Get().Stage
        if ($this.Stage -eq 'Absent' -and $current -eq 'Purged') {
            return $true
        }
        if ($current -ne $this.Stage) {
            return $false
        }
        if ($current -notin 'Base', 'Child') {
            return $true
        }
        return Test-LabMachine $current
    }

    [void] Set() {
        if (!$this.Test()) {
            Set-LabStage $this.Stage
        }
        if (!$this.Test()) {
            throw 'Lab VM does not match the requested configuration'
        }
    }
}

function Test-LabMachine {
    param([string]$Stage)
    $ErrorActionPreference = 'Stop'
    $vm = Get-VM -Name $labName
    $cpu = Get-VMProcessor -VMName $labName
    if ($Stage -eq 'Child' -and !(Get-Item -LiteralPath $parent).IsReadOnly) {
        return $false
    }
    if ($Stage -eq 'Base' -and (Test-Path -LiteralPath $media) -and $media -notin @(Get-VMDvdDrive -VMName $labName | Select-Object -ExpandProperty Path)) {
        return $false
    }
    if ((Get-VMNetworkAdapter -VMName $labName).SwitchId -ne 'c08cb7b8-9b3c-408e-8e30-5e16a3aeb444') {
        return $false
    }
    return $vm.Generation -eq 2 -and $vm.MemoryStartup -eq 8GB -and $cpu.Count -eq 4 -and
    $cpu.ExposeVirtualizationExtensions -and (Get-VMSecurity -VMName $labName).TpmEnabled -and
    (Get-VMFirmware -VMName $labName).SecureBoot -eq 'On' -and !$vm.AutomaticCheckpointsEnabled
}
