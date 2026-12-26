# Active Directory Lab Documentation: lab.local
Omar Ben Abdelaziz Adafer, December 2026

## Overview and environment

I built a working Active Directory domain, lab.local, on KVM and used it to practise the daily work of a junior help desk technician: accounts, Group Policy, shared folders, troubleshooting and recovery. I completed my 33-item checklist using one Windows 10 client, and tested each item and broke several of them on purpose. This lab is the identity layer for the five labs that follow (network, ticketing, file server and backup, cloud identity, security).

| Machine | Role                                        | OS                                      | IP address          | RAM / disk     |
| ------- | ------------------------------------------- | --------------------------------------- | ------------------- | -------------- |
| DC01    | Domain controller: AD DS, DNS, DHCP         | Windows Server 2022 Standard Evaluation | 192.168.100.10      | 2 GB / 40 GB   |
| DC02    | Second domain controller (replication test) | Windows Server 2022 Standard Evaluation | 192.168.100.20      | 1.5 GB / 20 GB |
| FS01    | HR, IT and Sales shares                     | Windows Server 2022 Standard Evaluation | 192.168.100.30      | 2 GB / 20 GB   |
| Client  | Domain-joined workstation                   | Windows 10                              | DHCP (one reserved) | 3 GB / 30 GB   |

Hypervisor: KVM with libvirt on Pop!\_OS, 16 GB RAM, Ryzen 5 PRO 5655G.

## 1. Core setup

The domain controller runs AD DS, DNS and DHCP, and a Windows 10 client joins the domain and logs in with a domain user.

| Checklist item                            | What I did                                                                                                                    | Screenshot and proof       |
| ----------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------- | -------------------------- |
| Promote a server and create lab.local     | Installed the AD DS role and promoted the server to a domain controller in a new forest                                       | Figure 1.01                |
| Static IP for the DC                      | Set a fixed IP, mask, gateway and DNS on the DC                                                                               | Figure 1.02                |
| DC is the DNS server, clients point to it | Confirmed the lab.local zone and the DC's host record, and checked that clients use the DC                                    | Figure 1.03<br>Figure 1.04 |
| DHCP scope with the DC as DNS             | Created a scope with an address range, the gateway (option 003), the DNS server (option 006) and the domain name (option 015) | Figure 1.05                |
| One DHCP reservation                      | Reserved an address for one device by its MAC address                                                                         | Figure 1.06                |
| Join a client                             | Set the DC as DNS, renamed the PC and joined it to lab.local                                                                  | Figure 1.07                |
| Log in as a domain user                   | Signed in as a domain user and confirmed the identity                                                                         | Figure 1.08                |
### Evidence

*Figure 1.01 : Active Directory Users and Computers showing lab.local*
![lab.local in Active Directory Users and Computers ](images/AD-1-01-AD-DS.png)

*Figure 1.02 : The IPv4 properties window for the DC*
![Static IP for the DC ](images/AD-1-02-IP-static.png)

*Figure 1.03 : DNS Manager with the forward zone open showing lab.local*
![lab.local forward lookup zone ](images/AD-1-03-DNS-lab-local-zone.png)

*Figure 1.04 : `ipconfig /all` on a client showing the DC as DNS server.*
![DC as DNS server showing by client ](images/AD-1-04-DC-As-DNS-Server.png)

*Figure 1.05 : DHCP console showing the scope and its options*
![DHCP scope and options ](images/AD-1-05-DHCP-scope-options.png)

*Figure 1.06 : The Reservations list that shows the Client IP address*
![Reservation list ](images/AD-1-06-Reservation.png)

*Figure 1.07 : System properties on the client showing the domain*
![Client join the DC](images/AD-1-07-joining-client.png)

*Figure 1.08 : The login screen with the domain name*
![Domain user login](images/AD-1-08-log-domain-user.png)


## 2. Users, groups and OUs

I organised the domain into OUs that mirror a company (HR, Sales, IT), created accounts by hand and in bulk, and practised the account tasks a help desk handles every week. Access is always given to groups, never to single users.

| Checklist item                               | What I did                                                                                                   | Screenshot and proof             |
| -------------------------------------------- | ------------------------------------------------------------------------------------------------------------ | -------------------------------- |
| Create users by hand                         | Made users in Active Directory Users and Computers, in the correct OU                                        | Figure 2.01                      |
| Create 10 users from a CSV                   | Wrote a PowerShell script that reads a CSV and runs `New-ADUser` for each row                                | Figure 2.02a<br><br>Figure 2.02b |
| Reset a password, force change at next logon | Reset the password and ticked "User must change password at next logon"                                      | Figure 2.03                      |
| Lock and unlock an account                   | Typed wrong passwords until the lockout threshold, then unlocked the account                                 | Figure 2.04                      |
| Disable, re-enable and delete a user         | Disabled the account, re-enabled it, then deleted a test account, and checked what access was lost each time | Figure 2.05a<br><br>Figure 2.05b |
| Build OUs and move users                     | Created the HR, IT and Sales OUs and moved users between them                                                | Figure 2.06a<br><br>Figure 2.06b |
| Security groups                              | Created groups per department and gave folder access to the groups only                                      | Figure 2.07                      |
| Expiry on a temporary account                | Set an account expiry date for a temporary employee                                                          | Figure 2.08                      |

### Evidence

*Figure 2.01 : new user properties*
![new user properties ](images/AD-2-01-new-user.png)

*Figure 2.02a : the script used to Create users from a CSV file*
```powershell
Import-Module ActiveDirectory

$CsvPath = "C:\Scripts\users.csv"

$Users = Import-Csv -Path $CsvPath

foreach ($User in $Users) {
    if (Get-ADUser -Filter "SamAccountName -eq '$($User.SamAccountName)'") {
        Write-Warning "User $($User.SamAccountName) already exists. Skipping..."
        continue
    }

    $SecurePassword = ConvertTo-SecureString $User.Password -AsPlainText -Force

    $UserParams = @{
        Name                   = "$($User.Firstname) $($User.Lastname)"
        GivenName              = $User.Firstname
        Surname                = $User.Lastname
        SamAccountName         = $User.SamAccountName
        UserPrincipalName      = $User.UserPrincipalName
        Department             = $User.Department
        Title                  = $User.Title
        AccountPassword        = $SecurePassword
        Enabled                = $true
        ChangePasswordAtLogon  = $true
        Path                   = "OU=LabUsers,DC=lab,DC=local"
    }

    try {
        New-ADUser @UserParams
        Write-Host "Successfully created user: $($User.SamAccountName)" -ForegroundColor Green
    }
    catch {
        Write-Error "Failed to create user $($User.SamAccountName): $_"
    }
}
```
**Note :** The users were created in the LabUsers OU and then moved to their respective department OUs (Figure 2.06a, Figure 2.06b).

*Figure 2.02b : The CSV layout the script reads (password values hidden)*

| Firstname | Lastname | SamAccountName | UserPrincipalName  | Department | Title                 | Password |
| --------- | -------- | -------------- | ------------------ | ---------- | --------------------- | -------- |
| Yasmine   | Benali   | ybenali        | ybenali@lab.local  | HR         | HR Manager            | (hidden) |
| Sofiane   | Boudiaf  | sboudiaf       | sboudiaf@lab.local | IT         | IT Support Technician | (hidden) |
| Walid     | Cherif   | wcherif        | wcherif@lab.local  | Sales      | Account Executive     | (hidden) |

**Note :** For the starting password, I read the initial passwords from `users.csv`, converted them to a `SecureString` in memory via `ConvertTo-SecureString -AsPlainText -Force` and assigned it with `AccountPassword`, then activated it with `Enabled = $true`, and enforced for reset on first sign-in with `ChangePasswordAtLogon = $true`.

*Figure 2.03 : the password reset dialog*
![the password reset dialog  ](images/AD-2-03-reset-password.png)

*Figure 2.04 : `Get-ADUser name -Properties LockedOut` before and after `Unlock-ADAccount`*
![lockedout account state before and after unlocking  ](images/AD-2-04-lockedout-account-unlock.png)

*Figure 2.05a :  disabled account message when login*
![account disabled message  ](images/AD-2-05a-disable-account.png)

*Figure 2.05b : deleted account message when login*
![deleted account message  ](images/AD-2-05b-delete-account.png)
**Note:** lost access to the account in both states (disabled, deleted)

*Figure 2.06a : User "Sofiane Boudiaf" before moving (IT OU)*
![User "Sofiane Boudiaf" before moving (IT OU) ](images/AD-2-06a-before-move.png)

*Figure 2.06b : User "Sofiane Boudiaf" after moving (HR OU)*
![User "Sofiane Boudiaf" after moving (HR OU)  ](images/AD-2-06b-after-move.png)

*Figure 2.07 : HR-team security group members list*
![HR-team security group members list ](images/AD-2-07-group-member-list.png)

*Figure 2.08 : The Account tab with the expiry date*
![The Account tab with the expiry date ](images/AD-2-08-expiry-date-account.png)

## 3. Group Policy

I built seven Group Policy tasks and checked each one on a client with `gpupdate /force` and `gpresult /r`.

| Checklist item                                       | What I did                                                                                                                                    | Screenshot and proof             |
| ---------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------- |
| Password and lockout policy                          | Set minimum length, complexity and lockout after 5 failed attempts in the Default Domain Policy (these settings do not apply from an OU link) | Figure 3.01                      |
| Map a network drive                                  | Used Group Policy Preferences to map a drive for one department                                                                               | Figure 3.02                      |
| Deploy a shared printer                              | Added a shared printer by policy                                                                                                              | Figure 3.03                      |
| Wallpaper or lock screen                             | Set a wallpaper by policy                                                                                                                     | Figure 3.04                      |
| Block Control Panel, Command Prompt or USB           | Applied the restriction to standard users                                                                                                     | Figure 3.05                      |
| Link a GPO to an OU, test inheritance and a conflict | Linked a GPO to an OU, then created two GPOs that set the same value and checked which one won                                                | Figure 3.06a<br><br>Figure 3.06b |
| Group Policy Results                                 | Ran `gpresult /h C:\report.html` on the client, and explained one policy that did not apply                                                   | Figure 3.07                      |

### Evidence

*Figure 3.01 : The policy settings for password and lockout in Default Domain Policy*
![The policy settings for password and lockout  ](images/AD-3-01-password-lockout-policy.png)

*Figure 3.02 : The network drive in File Explorer on a client*
![The network drive in File Explorer on a client  ](images/AD-3-02-map-network-drive.png)

*Figure 3.03 : The shared printer on the client machine*
![The shared printer on the client machine ](images/AD-3-03-shared-printer.png)

*Figure 3.04 : The wallpaper policy setting*
![The wallpaper policy setting ](images/AD-3-04-wallpaper-policy.png)

*Figure 3.05 : the cancelled message on the client machine*
![the cancelled message on the client machine ](images/AD-3-05-restriction-standard-users.png)

*Figure 3.06a : Group Policy Inheritance tab showing two GPO conflict*
![Group Policy Inheritance tab ](images/AD-3-06-GPO-conflict.png)

*Figure 3.06b : The winning GPO*
![Winning GPO ](images/AD-3-06b-winning-GPO.png)

*Figure 3.07 : The report "Denied" section with the reason*
![The report "Denied" section with the reason ](images/AD-3-07-Denied-GPO.png)
**Note :** The Sales-team users were able to use the USB storage while the other department was blocked from it, the Group Policy Results show that security filtering excluded the Sales-team users, as a fix I added the Sales-team to the security filtering then ran `gpupdate /force` on the client to apply the change and `gpresult /r` to confirm it worked.  

## 4. File server and permissions

I created department shares (HR, Sales, IT), controlled them with groups, and proved that an IT user cannot open the HR folder. The combination of share and NTFS permissions is the part to explain clearly: the stricter one wins.

| Checklist item                 | What I did                                                                                   | Screenshot and proof                                 |
| ------------------------------ | -------------------------------------------------------------------------------------------- | ---------------------------------------------------- |
| Create department shares       | Created the folders and shared them from the server                                          | Figure 4.01                                          |
| Share and NTFS permissions     | Set share permissions and NTFS permissions on each folder and worked out the combined result | Figure 4.02a<br><br>Figure 4.02b                     |
| IT user cannot open HR         | Logged in as an IT user and tried the HR share                                               | Figure 4.03                                          |
| Effective Access tab           | Used Advanced Security Settings, Effective Access, to check a user and a group on a folder   | Figure 4.04a<br><br>Figure 4.04b                     |
| Map the shares by Group Policy | Mapped the shares with Drive Maps and checked after login                                    | Figure 4.05                                          |
| Open a share by name and by IP | Opened `\\FS01\HR share` and `\\192.168.100.30\HR share`, then broke DNS and tried again     | Figure 4.06a<br><br>Figure 4.06b<br><br>Figure 4.06c |

**permission table :**

| groups\shares | HR share | IT share | Sales share |
| ------------- | -------- | -------- | ----------- |
| HR-team       | Modify   | None     | None        |
| IT-team       | None     | Modify   | None        |
| Sales-team    | None     | None     | Modify      |

### Evidence

*Figure 4.01 : The list of the three shares from a client*
![The share folders ](images/AD-4-01-share-folders.png)

*Figure 4.02a : The Share Permissions tab for HR share folder*
![The Share Permissions tab ](images/AD-4-02-share-Permissions.png)

*Figure 4.02b : The security Permissions tab for HR share folder*
![The security Permissions tab ](images/AD-4-02-security-Permissions.png)
**Note :** share permission gives Authenticated Users Change, NTFS gives only the department group Modify, so a user outside the group ends up with no access because the stricter permission wins

*Figure 4.03 : The "Access is denied" message*
![The "Access is denied" message ](images/AD-4-03-Access-denied.png)

*Figure 4.04a : The Effective Access result for one allowed user*
![The Effective Access result for one allowed user ](images/AD-4-04a-Effective-Access-allowed-user.png)

*Figure 4.04b :  Effective Access result for one denied user*
![The Effective Access result for one denied user ](images/AD-4-04b-Effective-Access-denied-user.png)

*Figure 4.05 : The Drive Maps policy*
![The Drive Maps policy ](images/AD-4-05-mapped-drive-policy.png)

*Figure 4.06a : Share folder open by name before DNS broke*
![Share folder open by name ](images/AD-4-06a-share-open-name.png)

*Figure 4.06b : Share folder open by name after DNS broke*
![Share folder open by name after DNS broke ](images/AD-4-06b-share-open-name-broken-DNS.png)

*Figure 4.06c : Share folder open by IP after DNS broke*
![Share folder open by IP after DNS broke ](images/AD-4-06c-share-open-IP-broken-DNS.png)
**Note :** before the DNS broke share was opened by both name and IP, but after it broke, it was only opened by IP and not by name

## 5. Break and fix log

This is the section interviewers care about most. For each failure I caused it on purpose, recorded the symptom, diagnosed it and fixed it.

| Failure I caused              | Symptom I saw                                                         | How I diagnosed it                                                                                                  | How I fixed it                                                                                | Screenshot and proof                                                                     |
| ----------------------------- | --------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| Client cannot join the domain | "An Active Directory domain controller could not be contacted"        | `ipconfig /all` showed DNS pointing to the router; `nslookup lab.local` failed                                      | Set DNS to the DC's IP, then joined again                                                     | Figure 5.01a<br><br>Figure 5.01b                                                         |
| User cannot log in            | The disabled message when trying to login                             | `Get-ADUser -Identity ramrani \| Select-Object SamAccountName, Enabled` to confirm the account state                | Ran `Enable-ADAccount -Identity ramrani` to enable the account                                | Figure 2.05a (disabled message)<br><br>Figure 5.02<br>                                   |
| GPO does not apply            | the USB block did not apply for Sales-team users                      | Checked the OU link, the security filtering and which OU the user sits in, then `gpupdate /force` and `gpresult /r` | Added the user's group to the security filtering                                              | Figure 3.07 (The report "Denied" section)<br><br>Figure 5.03                             |
| Shared folder access denied   | "Access is denied"                                                    | `whoami /groups` and the Effective Access tab                                                                       | Added the user to the right group, then logged off and on                                     | Figure 4.03<br>(The "Access is denied" message )<br><br>Figure 5.04a<br><br>Figure 5.04b |
| Domain controller offline     | Logged-in users kept working; new logins and network resources failed | Checked that the DC was off; saw cached credentials working                                                         | Started the DC and checked DNS and AD services (a second DC removes this risk; see section 6) | Figure 6.04b (DC01 is powered off)<br><br>Figure 5.05a<br><br>Figure 5.05b               |
| DC replication failure        | `repadmin /showrepl` reported a DNS lookup failure for DC02           | `repadmin /replsummary`, `/showrepl`, `dcdiag /q`, then checking the DNS records                                    | removed stale A records, ran `repadmin /syncall /AdeP`                                        | Figure 5.06<br><br>Figure 6.04d                                                          |

**Commands used.**  `ipconfig /all`, `nslookup lab.local`, `gpupdate /force`, `gpresult /r`, `whoami /groups`, `Get-ADUser -Identity name | Select-Object SamAccountName, Enabled` and `Enable-ADAccount -Identity ramrani`.

### Evidence

*Figure 5.01a : `ipconfig /all` before DNS change (DNS point to the router)*
![`ipconfig /all` before DNS change ](images/AD-5-01a-client-using-wrong-DNS.png)

*Figure 5.01b : `ipconfig /all` after DNS change (DNS point to the DC's IP)*
![`ipconfig /all` after DNS change ](images/AD-5-01b-client-using-right-DNS.png)

*Figure 5.02 : User account state (Enabled)*
![ramrani account state (Enabled) ](images/AD-5-02-enabled-account.png)

*Figure 5.03 : The GPO "USB block policy" in the applied section*
![The GPO "USB block policy" in the applied section ](images/AD-5-03-Applied-GPO.png)

*Figure 5.04a : `whoami/groups` before the correction of the group*
![`whoami/groups` before the correction ](images/AD-5-04a-wrong-group.png)

*Figure 5.04b : `whoami/groups` after the correction of the group*
![`whoami/groups` after the correction ](images/AD-5-04b-correct-group.png)

*Figure 5.05a : Logged-in users kept working but network resources failed*
![Logged-in users kept working but network resources failed ](images/AD-5-05a-network-resources-failed.png)

*Figure 5.05b : New logins failed*
![New logins failed ](images/AD-5-05b-new-logged-in-users-failed.png)

*Figure 5.06 : `repadmin /showrepl` reported a DNS lookup failure for DC02*
![DNS lookup failure on DC02 ](images/AD-5-06-DNS-lookup-failure.png) 
## 6. Bonus items

These five items show least privilege, recovery and resilience, which link directly to security and to the later phases of the home lab.

| Checklist item                | What I did                                                                            | Screenshot and proof                                                     |
| ----------------------------- | ------------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| Delegation                    | Used Delegation of Control on an OU so the IT-team can reset passwords only           | Figure 6.01                                                              |
| AD Recycle Bin                | Enabled the Recycle Bin, deleted a test user and restored it                          | Figure 6.02a<br><br>Figure 6.02b                                         |
| Back up the DC (System State) | Ran a System State backup with Windows Server Backup                                  | Figure 6.03                                                              |
| Second domain controller      | Added DC02, checked replication, shut down DC01 and logged in from a client           | Figure 6.04a<br><br>Figure 6.04b<br><br>Figure 6.04c<br><br>Figure 6.04d |
| RSAT from a client            | Installed the Remote Server Administration Tools and managed the domain from a client | Figure 6.05                                                              |

### Evidence

*Figure 6.01 : The wizard's last page showing the permission for the IT-team to reset password*
![The wizard's last page showing the permission ](images/AD-6-01-Delegation-IT-reset-password.png)
**Delegation permitted :** Reset user passwords and forced password change at next logon.
**Delegation denied :**  Create, delete, and manage user accounts, Create, delete and manage groups.

*Figure 6.02a : the Deleted Objects result in Active Directory Administrative Center*
![the Deleted Objects result ](images/AD-6-02a-Recycle-Bin.png)

*Figure 6.02b : Restore a deleted object (User "Rayan Amrani" )*
![Restore the deleted object ](images/AD-6-02b-restored-user.png)

*Figure 6.03 : The backup and system state recovery messages*
![The backup and system state recovery messages ](images/AD-6-03-DC-backup-system-state.png)
**Note :** To restore a Domain Controller's System State, boot into Directory Services Restore Mode (DSRM) so Active Directory services stay offline during recovery, restore the System State backup, and reboot normally

*Figure 6.04a : Both DCs in the Domain Controllers OU*
![Both DCs in the Domain Controllers OU ](images/AD-6-04a-DCs-Domain-Controllers-OU.png)

*Figure 6.04b : DC01 is powered off*
![DC01 is powered off ](images/AD-6-04b-DC01-powered-off.png)

*Figure 6.04c : `nltest /dsgetdc:lab.local` command shows DC02 while DC01 is off*
![`nltest /dsgetdc:lab.local` command show DC02](images/AD-6-04c-client-login-DC02.png)
**Note :** when DC01 is off, DC02 keeps core domain operations like user and computer authentication, Group Policy application and also hosts the DNS Server role and acts as a Global Catalog.

*Figure 6.04d : Clean replication summary for `repadmin /replsummary`*
![Clean replication summary ](images/AD-6-04d-clean-summary.png)

*Figure 6.05 : Group policy management open on the client*
![Group policy management open on the client ](images/AD-6-05-RSAT-GPO-client.png)

## Lessons learned

**The hardest failure to diagnose, and the clue that solved it :**
The hardest failure to diagnose was replication between the domain controllers. `repadmin /replsummary` showed failures, and `repadmin /showrepl` showed "The DSA operation is unable to proceed because of a DNS lookup failure" for DC02. That pointed to DNS, not to AD itself. I went through the DNS records and found stale entries from before I changed the IP addresses and removed old A records for DC01 and DC02. After I removed them, I ran `dcdiag /q` to check for remaining errors and `repadmin /syncall /AdeP` to force replication. `/replsummary` then showed no failures, and DC02 worked again as the second controller.

**One thing I would build differently if I started again :** 
I would plan the IP addresses before building anything: a fixed address for each server (DC01, DC02, FS01), a separate DHCP range for clients, an exclusion so the two never overlap, and a reservation for devices that need a fixed address. Instead, I changed addresses and the DHCP scope along the way. That left stale DNS records for the old addresses, old leases from the previous scope, and clients on the wrong network. It also caused connectivity problems and replication errors between the domain controllers, because they were still pointing at the old addresses. For the next phase I'm writing the IP plan and naming convention first, and I keep them up to date in the documentation.

**One thing I now check first when something breaks, and why :**
When a client can't reach the domain, or a GPO doesn't apply even though the policy looks correct in Group Policy Management, I check the client's network settings first with `ipconfig /all`. I look at the IP address, the DNS server and the DHCP server. Twice, while testing DC02 and changing the DHCP scope, the client had an address on a different network because of an old lease from the previous DHCP scope I tested, so it couldn't reach the domain controller. Without the DC, the client can't resolve the domain or download policies, which is why the wallpaper stayed black. Checking the IP and DNS first saves time, because Group Policy Results and the policy settings can't help if the client never reaches the DC.

## Next phases

The next phases reuse this domain: the network lab puts a router between segments and keeps DNS and DHCP working, ticketing authenticates against these accounts, and the file server and backup lab extends section 4.

