# Run on PC01 (Windows 11), Terminal as Administrator, before joining the domain.
# Static IP, and DNS pointing to the domain controller (not to a public DNS: the client finds the DC through DNS).

$if = (Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -like '*Hyper-V*' }).Name
New-NetIPAddress -InterfaceAlias $if -IPAddress 192.168.50.21 -PrefixLength 24 -DefaultGateway 192.168.50.1
Set-DnsClientServerAddress -InterfaceAlias $if -ServerAddresses 192.168.50.10

nslookup pyme.lab   # must answer 192.168.50.10 before joining the domain
