# Commands I used on DC01 (PowerShell as Administrator) to verify the setup and resolve the tickets.

# --- Domain and DNS ---
Get-ADDomain | Select-Object DNSRoot, NetBIOSName
Get-DnsServerForwarder

# --- Users and groups ---
Get-ADUser -Filter * -SearchBase "OU=Usuarios,OU=Pyme,DC=pyme,DC=lab" |
    Format-Table SamAccountName, DistinguishedName -AutoSize
"GG_Administracion","GG_Ventas","GG_Deposito","GG_Sistemas","Admins. del dominio" |
    ForEach-Object { "`n== $_"; Get-ADGroupMember $_ | Select-Object -ExpandProperty SamAccountName }

# --- NTFS permissions on the shared folders ---
"Administracion","Ventas","General" | ForEach-Object {
    "`n== $_"; (Get-Acl "C:\Compartido\$_").Access | Format-Table IdentityReference, FileSystemRights, AccessControlType -AutoSize }

# --- Password and lockout policy ---
Get-ADDefaultDomainPasswordPolicy |
    Format-List MinPasswordLength, PasswordHistoryCount, LockoutThreshold, LockoutDuration, LockoutObservationWindow

# --- Ticket 2: locked account ---
Search-ADAccount -LockedOut | Select-Object Name, SamAccountName
Get-ADUser diego.paz -Properties LockedOut, BadLogonCount, LastBadPasswordAttempt |
    Format-List Name, LockedOut, BadLogonCount, LastBadPasswordAttempt
Unlock-ADAccount diego.paz

# --- Ticket 3: new user (created by copying a coworker in ADUC), verification ---
Get-ADUser valentina.luna -Properties MemberOf | Format-List Name, DistinguishedName, MemberOf

# --- Ticket 4: employee left (disable, remove groups, move to Bajas) ---
Get-ADUser lucas.sosa -Properties Description, MemberOf |
    Format-List Name, Enabled, DistinguishedName, Description, MemberOf
Search-ADAccount -AccountDisabled -UsersOnly | Select-Object Name

# --- Ticket 5: access to a folder after being added to a group ---
Add-ADGroupMember GG_Administracion -Members julieta.medina
# On PC01, as the user:  whoami /groups | findstr GG_   -> the new group appears only after logging off and on again

# --- Ticket 6: mapped drive missing (user outside the OU where the GPO is linked) ---
Get-ADUser ana.quiroga | Move-ADObject -TargetPath "OU=Sistemas,OU=Usuarios,OU=Pyme,DC=pyme,DC=lab"
# On PC01, as the user:  gpupdate /force   then   gpresult /r /scope user
