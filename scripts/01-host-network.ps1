# Run on the Hyper-V host (Windows 10 Pro), PowerShell as Administrator.
# Enables Hyper-V and creates an internal lab network (192.168.50.0/24) with NAT to the internet.

Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All   # requires a reboot

New-VMSwitch -Name "LabNet" -SwitchType Internal
New-NetIPAddress -IPAddress 192.168.50.1 -PrefixLength 24 -InterfaceAlias "vEthernet (LabNet)"
New-NetNat -Name "LabNAT" -InternalIPInterfaceAddressPrefix 192.168.50.0/24
