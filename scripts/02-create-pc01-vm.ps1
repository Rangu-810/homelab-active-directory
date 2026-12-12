# Run on the Hyper-V host, PowerShell as Administrator.
# Creates the Windows 11 client VM. Windows 11 needs Generation 2, a virtual TPM and 4 GB of RAM at install time.

$iso = "D:\ISOs\<Windows 11 Enterprise evaluation ISO>.iso"

New-VM -Name PC01 -Generation 2 -MemoryStartupBytes 4GB -Path C:\VMs `
       -NewVHDPath C:\VMs\PC01\PC01.vhdx -NewVHDSizeBytes 64GB -SwitchName LabNet
Set-VMMemory    -VMName PC01 -DynamicMemoryEnabled $false
Set-VMProcessor -VMName PC01 -Count 2
Set-VM          -Name   PC01 -AutomaticCheckpointsEnabled $false
Set-VMKeyProtector -VMName PC01 -NewLocalKeyProtector   # required before enabling the TPM
Enable-VMTPM       -VMName PC01
Add-VMDvdDrive  -VMName PC01 -Path $iso
Set-VMFirmware  -VMName PC01 -FirstBootDevice (Get-VMDvdDrive -VMName PC01)
