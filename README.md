# Homelab: Active Directory for a small business

A hands-on lab where I built and supported the IT environment of a fictional small company ("Pyme Lab") using Hyper-V: a Windows Server 2025 domain controller that manages users, groups, permissions, shared folders and Group Policy, and a Windows 11 workstation joined to the domain. Then I solved six typical help desk tickets on it.

_Built in December 2026. All users and names are fictional. The UI of the servers is in Spanish._

## Environment

```
           Internet
              │
     ┌────────┴────────┐
     │  Host (Hyper-V) │  Windows 10 Pro · 192.168.50.1 · NAT gateway
     └────────┬────────┘
              │  internal virtual switch "LabNet" (192.168.50.0/24)
      ┌───────┴────────┐
 ┌────┴─────┐     ┌────┴─────┐
 │   DC01   │     │   PC01   │
 │ .50.10   │     │ .50.21   │
 └──────────┘     └──────────┘
```

| Machine | OS | IP | Role |
|---|---|---|---|
| Host | Windows 10 Pro + Hyper-V | 192.168.50.1 | NAT gateway to the internet |
| DC01 | Windows Server 2025 Standard (evaluation) | 192.168.50.10 | Domain controller, DNS, file server |
| PC01 | Windows 11 Enterprise (evaluation) | 192.168.50.21 | Office workstation |

Domain: `pyme.lab` (NetBIOS `PYME`)

## What I configured

### 1. Virtual network
Hyper-V internal switch with NAT, so the VMs talk to each other and reach the internet through the host. → [scripts/01-host-network.ps1](scripts/01-host-network.ps1)

### 2. Domain controller and DNS
- Generation 2 VM, static IP, AD DS role, new forest `pyme.lab`.
- DNS on the DC (clients find the domain controller through DNS), with forwarders to `8.8.8.8` and `1.1.1.1` for internet names.

![DNS forwarders](screenshots/01-dns-forwarders.png)
![Domain check](screenshots/02-domain-check-powershell.png)

### 3. Organizational units, users and groups
```
pyme.lab
└── Pyme
    ├── Usuarios (Users)
    │   ├── Administracion (Admin)
    │   ├── Ventas (Sales)
    │   ├── Deposito (Warehouse)
    │   └── Sistemas (IT)
    ├── Equipos (Computers)
    └── Grupos (Groups)
```
- 10 users created by hand, each in the OU of their department, with "must change password at next logon".
- 4 global security groups (`GG_Administracion`, `GG_Ventas`, `GG_Deposito`, `GG_Sistemas`). Permissions are given to groups, not to people.
- Only the IT user is a member of Domain Admins (least privilege).

![OU structure](screenshots/03-ou-structure.png)
![Security groups](screenshots/05-security-groups.png)

### 4. Shared folder with permissions per department
- `C:\Compartido` shared as `\\DC01\Compartido`, with subfolders `Administracion`, `Ventas` and `General`.
- **Share permissions:** Authenticated Users → Change. **NTFS permissions** do the fine control: inheritance disabled, the built-in `Users` group removed (on a DC it includes every domain user), each department group gets Modify on its own folder, Domain Users get Modify on `General`.
- When share and NTFS permissions combine, the most restrictive one wins.

![NTFS permissions](screenshots/07-ntfs-permissions.png)

### 5. Domain-joined workstation
- Windows 11 VM (Generation 2, virtual TPM, 4 GB fixed RAM). → [scripts/02-create-pc01-vm.ps1](scripts/02-create-pc01-vm.ps1)
- Static IP with **DNS pointing to DC01**, then joined to `pyme.lab` and moved to the `Equipos` OU. → [scripts/03-client-network.ps1](scripts/03-client-network.ps1)
- Test: a Sales user can open `Ventas` and `General`, and gets **access denied** on `Administracion`.

![Access denied](screenshots/09-access-denied-sales-user.png)

### 6. Group Policy
| GPO | Linked to | Setting | Verified |
|---|---|---|---|
| Default Domain Policy | Domain root | Min. length 10, history 5, lockout after 5 attempts for 15 min | Weak passwords rejected; account locked after 5 attempts |
| Mapeo Compartido | `Pyme\Usuarios` | User **preference**: drive `S:` → `\\DC01\Compartido` | `S:` appears for every user |
| Restricciones Deposito | `Pyme\Usuarios\Deposito` | User **policy**: no access to Control Panel and Settings | Blocked for warehouse users only |
| Mensaje Inicio Sesion | `Pyme\Equipos` | **Computer** policy: logon banner | Shown on PC01 before logon |

Verified on PC01 with `gpupdate /force` and `gpresult /r /scope user`.

![Drive mapping GPO](screenshots/11-gpo-drive-mapping.png)
![Mapped drive](screenshots/12-mapped-drive-s.png)
![Logon banner](screenshots/13-logon-banner.png)
![gpresult](screenshots/15-gpresult-warehouse-user.png)

## Help desk tickets I simulated

| # | Ticket | What I checked | How I solved it |
|---|---|---|---|
| 1 | "I forgot my password" | Who is asking; account status | Reset the password in ADUC with "must change at next logon" and unlock. The user had to set a new one that meets the policy. |
| 2 | "My account is locked" | `Search-ADAccount -LockedOut`, `BadLogonCount`, `LastBadPasswordAttempt` | Unlocked the account (`Unlock-ADAccount`) and confirmed the user can log on. |
| 3 | "A new employee starts in Sales" | Request comes from HR; a coworker with the same role | Copied an existing Sales user in ADUC, so the new user gets the same OU and groups. Tested access as the new user. |
| 4 | "An employee left" | Request comes from HR; user's groups | **Disabled** the account (not deleted), added a description with the date and ticket, removed group memberships and moved it to a `Bajas` (leavers) OU. |
| 5 | "I still can't open the Admin folder" (after being given access) | `Get-ADGroupMember` (user is in the group) vs `whoami /groups` on PC01 (group missing) | The access token is built at logon, so the session did not have the new group yet. Logging off and on fixed it. |
| 6 | "My S: drive is missing" | `gpresult /r /scope user`: user DN was in `CN=Users` and no GPO was applied | The user was outside the OU where the GPO is linked. Moved it back to its OU, `gpupdate /force` and a new logon. |

Commands used: [scripts/04-checks-and-helpdesk.ps1](scripts/04-checks-and-helpdesk.ps1)

![Locked account](screenshots/17-ticket2-locked-account.png)
![Token before logoff](screenshots/20-ticket5-token-before-logoff.png)
![Token after logoff](screenshots/21-ticket5-token-after-logoff.png)
![User in wrong OU](screenshots/22-ticket6-user-in-wrong-ou.png)

## Problems I ran into and how I fixed them
- **The VM did not boot from the ISO** ("boot loader failed"): Generation 2 VMs need a key press at "Press any key to boot from CD or DVD". I turned it off, started it again and pressed the space bar right away.
- **"Access denied" when setting the IP on PC01:** the terminal was not elevated. I opened Terminal (Admin).
- **PC01 could not resolve `pyme.lab` (DNS timeout):** DC01 was turned off. Lesson: always start the domain controller first.
- **A standard user could not log on to the VM:** Hyper-V *Enhanced Session* uses Remote Desktop, and normal users don't have that right. I switched to the basic session.
- **`gpresult` showed no GPOs for Administrator:** the account lives in the default `Users` container, not in the OU where the GPOs are linked. That is expected, and it is the same root cause as ticket 6.
- **Wrong group in the share permissions:** I first added the built-in `Users` group with Read. I replaced it with `Authenticated Users` → Change and used "Check Names" to pick the right group.

## What I learned
- Active Directory depends on DNS: clients must use the DC as their DNS server.
- OUs are for organizing and applying GPOs; groups are for permissions.
- Share vs NTFS permissions, inheritance, and why `Modify` is enough for users.
- Computer vs user configuration, policies vs preferences, and how to verify with `gpresult`.
- Password policy only works when it is set at the domain root.
- A user's group membership is read at logon (access token).
- Disable accounts instead of deleting them when someone leaves.

## Skills
Windows Server 2025 · Active Directory · DNS · Group Policy · NTFS and share permissions · Hyper-V · Windows 11 · PowerShell (basic) · Help desk troubleshooting
