#Requires -RunAsAdministrator
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = 'D:\windows-config-e2e'
$iso = "$root\iso\Windows11.iso"
$path = "$root\Windows11.vhdx"
$record = Get-Content -LiteralPath "$root\owner.json" -Raw | ConvertFrom-Json
$vm = Get-VM -Name windows-config-e2e
$vhd = Get-VHD -Path $path
$drives = @(Get-VMHardDiskDrive -VM $vm)
if ($vm.Id.ToString() -ne $record.VmId -or $vm.State -ne 'Off' -or $drives.Count -ne 1 -or
    $drives[0].Path -ne $path -or $vhd.DiskIdentifier -ne $record.DiskId -or $vhd.Attached -or
    $vhd.VhdType -ne 'Dynamic' -or (Get-Item -LiteralPath $path).IsReadOnly -or (Get-VMSnapshot -VM $vm)) {
    throw 'Expected an offline installation VM with its original writable VHDX'
}
if ($vhd.FileSize -gt 16MB) {
    throw 'Refusing to initialize a non-empty VHDX'
}
[xml]$answer = Get-Content -LiteralPath "$PSScriptRoot\Unattend.xml" -Raw
if (!$answer.unattend) {
    throw 'Missing answer file'
}
if ((Get-DiskImage -ImagePath $iso).Attached) {
    throw 'Eject the ISO on the host first'
}
$null = Mount-DiskImage -ImagePath $iso -StorageType ISO -Access ReadOnly
try {
    $source = (Get-DiskImage -ImagePath $iso | Get-Volume).DriveLetter
    $wim = "${source}:\sources\install.wim"
    $image = Get-WindowsImage -ImagePath $wim -Name 'Windows 11 Pro'
    if ($image.EditionId -ne 'Professional') {
        throw 'Windows 11 Pro not found'
    }
    $mounted = Mount-VHD -Path $path -NoDriveLetter -Passthru
    try {
        $disk = $mounted | Get-Disk
        if ($disk.Number -ne $mounted.DiskNumber -or $disk.IsBoot -or $disk.IsSystem -or
            $disk.PartitionStyle -ne 'RAW' -or $disk.Size -ne 80GB) {
            throw 'Expected a blank 80 GiB virtual disk'
        }
        $disk | Initialize-Disk -PartitionStyle GPT
        $efi = New-Partition -DiskNumber $disk.Number -Size 300MB -GptType '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}' -AssignDriveLetter
        $null = $efi | Format-Volume -FileSystem FAT32 -NewFileSystemLabel System -Confirm:$false
        $null = New-Partition -DiskNumber $disk.Number -Size 16MB -GptType '{e3c9e316-0b5c-4db8-817d-f92df00215ae}'
        $os = New-Partition -DiskNumber $disk.Number -UseMaximumSize -AssignDriveLetter
        $null = $os | Format-Volume -FileSystem NTFS -NewFileSystemLabel Windows -Confirm:$false
        if ($efi.DriveLetter -notmatch "^[A-Z]$" -or $os.DriveLetter -notmatch "^[A-Z]$" -or $efi.DriveLetter -eq $os.DriveLetter) {
            throw 'Expected two distinct drive letters'
        }
        $system = "$($efi.DriveLetter):"
        $target = "$($os.DriveLetter):\"
        Write-Output "Applying Windows 11 Pro to $target"
        $null = Expand-WindowsImage -ImagePath $wim -Index $image.ImageIndex -ApplyPath $target
        $panther = Join-Path $target 'Windows\Panther'
        [void][IO.Directory]::CreateDirectory($panther)
        Copy-Item -LiteralPath "$PSScriptRoot\Unattend.xml" -Destination $panther
        bcdboot.exe (Join-Path $target Windows) /s $system /f UEFI
        if ($LASTEXITCODE -ne 0) {
            throw 'BCDBoot failed'
        }
    }
    finally {
        Dismount-VHD -Path $path
    }
}
finally {
    $null = Dismount-DiskImage -ImagePath $iso
}

Set-VMFirmware -VMName $vm.Name -FirstBootDevice $drives[0]
Start-VM -VM $vm