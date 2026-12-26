# Ticketing Lab Documentation: GLPI help desk with AD login
Omar Ben Abdelaziz Adafer, December 2026

## Overview and environment

I built a help desk on GLPI that signs users in with their Active Directory accounts, set it up with profiles, support groups, categories and SLAs, and ran five tickets from open to closed. I logged five problems: two found during the build and three caused on purpose. This lab runs in the SERVERS segment behind the FW01 firewall built in the network lab.

| Machine | Role                                           | OS                        | RAM / disk   |
| ------- | ---------------------------------------------- | ------------------------- | ------------ |
| GLPI01  | Help desk server: Apache, PHP, MariaDB, GLPI   | Ubuntu Server 26.04.1 LTS | 2 GB / 20 GB |
| DC01    | Domain controller and DNS, source of the users | Windows Server 2022       | 2 GB / 40 GB |
| FW01    | Firewall between USERS and SERVERS             | OPNsense                  | 2 GB / 10 GB |
| Client  | Domain-joined workstation used to open tickets | Windows 10                | 3 GB / 30 GB |

| Item           | Value                                                              |
| -------------- | ------------------------------------------------------------------ |
| GLPI version   | GLPI 12.0.3                                                        |
| Server address | 192.168.100.40 (SERVERS), name `glpi.lab.local`                    |
| Access         | HTTPS from the USERS segment through a FW01 rule                   |
| Directory      | `lab.local` over LDAP on port 389 with a read-only service account |

Hypervisor: KVM with libvirt on Pop!\_OS, 16 GB RAM, Ryzen 5 PRO 5655G.

## 1. Build the server

I installed Ubuntu Server on GLPI01, gave it a static address, installed Apache, PHP and MariaDB, hardened the database by hand, and ran the GLPI web installer.

| Checklist item        | What I did                                                                                                                                                                                                  | Screenshot and proof |
| --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------- |
| Static address        | Set 192.168.100.40/24 with gateway 192.168.100.1 and the two DCs as DNS, search domain lab.local                                                                                                            | Figure 1.01          |
| Install the web stack | Installed Apache, PHP and MariaDB from the Ubuntu repositories                                                                                                                                              | Figure 1.02          |
| Harden the database   | The MariaDB secure script did not run for me, so I ran its steps by hand: set a root password, removed anonymous users, blocked remote root logins, dropped the `test` database and reloaded the privileges | Figure 1.03          |
| Database for GLPI     | Created a database and a dedicated user for GLPI with a lab-only password kept outside the repository                                                                                                       | Figure 1.04          |
| Install GLPI          | Ran the web installer and finished the first login                                                                                                                                                          | Figure 1.05          |

### Evidence

*Figure 1.01 : GLPI01 network settings: static address and default gateway*
![GLPI01 network settings: static address and default gateway ](images/TKT-1-01-static-ip.png)

*Figure 1.02 : Apache, PHP and MariaDB version*
![Apache, PHP and MariaDB version ](images/TKT-1-02-apache2-PHP-mariadb-version.png)

*Figure 1.03 : Database check after the manual hardening: no anonymous user, root only on localhost, no test database*
![Database check after the manual hardening: no anonymous user, root only on localhost, no test database ](images/TKT-1-03-db-hardening.png)

*Figure 1.04 : `glpi_user@localhost` limited to `glpi.*`; password excluded from repo*
![ `glpi_user@localhost` limited to `glpi.*`; password excluded from repo ](images/TKT-1-04-db-grants.png)

*Figure 1.05 : GLPI installer finished and the login page loads*
![GLPI installer finished and the login page loads ](images/TKT-1-05-glpi-installed.png)

The database hardening commands, with the password replaced by a placeholder:

```sql
ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('REPLACE_WITH_STRONG_ROOT_PASSWORD');
DELETE FROM mysql.user WHERE User='';
DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');
DROP DATABASE IF EXISTS test;
DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';
FLUSH PRIVILEGES;
```

## 2. Reach GLPI through FW01

Users sit in the USERS segment and GLPI01 in SERVERS, so the traffic crosses FW01 and needs a name and a rule.

| Checklist item            | What I did                                                                                                                                                                                        | Screenshot and proof           |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------ |
| DNS record                | Created the A record `glpi.lab.local` pointing to 192.168.100.40 on DC01                                                                                                                          | Figure 2.01                    |
| Firewall rule             | On the USERS interface of FW01, allowed `USERS net` to GLPI01 on TCP 80 and 443. The block rule for private networks stays below it                                                               | Figure 2.02                    |
| Open GLPI from the client | Opened `http://glpi.lab.local` in the client browser before securing it                                                                                                                           | Figure 2.03                    |
| Secure GLPI with HTTPS    | Created a self-signed certificate for `glpi.lab.local` with `openssl`, enabled it in Apache, and imported it into the client's trusted certificates, so the browser shows no "not secure" warning | Figure 2.04<br><br>Figure 1.05 |

### Evidence

*Figure 2.01 : The GLPI01 A record on DC01*
![The GLPI01 A record on DC01 ](images/TKT-2-01-GLPI01-A-record.png)

*Figure 2.02 : The GLPI01 rule in the USERS interface*
![The GLPI01 rule in the USERS interface ](images/TKT-2-02-USERS-GLPI01-rule.png)

*Figure 2.03 : The GLPI login page opened from the client through FW01, over HTTP before securing it*
![The GLPI login page opened from the client through FW01, over HTTP before securing it ](images/TKT-2-03-glpi-from-client.png)

*Figure 2.04 : Self-signed certificate for `glpi.lab.local` created with `openssl` and enabled in Apache*
![Self-signed certificate for `glpi.lab.local` created with `openssl` and enabled in Apache ](images/TKT-2-04-https-certificate.png)

## 3. Sign in with Active Directory

GLPI reads users from AD through a read-only service account, so people sign in with the password they already have and I do not manage a second set of accounts.

| Checklist item        | What I did                                                                                                                                                                              | Screenshot and proof |
| --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------- |
| Service account       | Created `svc-glpi` in the `Labusers` OU on DC01 with a long random password that never expires and no group beyond Domain Users, so it can read the directory but change nothing        | Figure 3.01          |
| LDAP connection       | In GLPI added the directory `lab.local` on port 389, BaseDN `OU=Labusers,DC=lab,DC=local`, bind account `svc-glpi@lab.local`, login field `samaccountname`, and ran the connection test | Figure 3.02          |
| Import users          | Imported the users from the HR, IT and Sales OUs                                                                                                                                        | Figure 3.03          |
| Sign in as an AD user | Logged in to GLPI with an AD account and its AD password                                                                                                                                | Figure 3.04          |

**Note :** the connection uses plain LDAP on port 389 which is acceptable only in the isolated lab, and `svc-glpi` sits in `Labusers` only for the same reason, where production would use a `ServiceAccounts` OU and LDAPS on 636.

### Evidence

*Figure 3.01 : `svc-glpi` in the Labusers OU on DC01*
![`svc-glpi` in the Labusers OU on DC01 ](images/TKT-3-01-svc-glpi-service-account.png)

*Figure 3.02 : The LDAP directory with the successful connection test*
![The LDAP directory with the successful connection test ](images/TKT-3-02-ldap-test.png)

*Figure 3.03 : The users imported from the HR, IT and Sales OUs*
![The users imported from the HR, IT and Sales OUs ](images/TKT-3-03-imported-users.png)

*Figure 3.04 : An AD user signed in to GLPI*
![An AD user signed in to GLPI ](images/TKT-3-04-ad-login.png)

## 4. Help desk setup

I split the users into two roles, created two support groups, added categories so tickets can be sorted, and set four SLAs, one per priority, so every ticket has a target time.

| Checklist item | What I did                                                                                                        | Screenshot and proof |
| -------------- | ----------------------------------------------------------------------------------------------------------------- | -------------------- |
| Profiles       | Gave two IT users the Technician profile and left all other users on Self-Service, the default for imported users | Figure 4.01          |
| Groups         | Created the groups Support L1 and Support L2 and put one technician in each                                       | Figure 4.02          |
| Categories     | Created Hardware, Software, Account and password, and Network                                                     | Figure 4.03a         |
| SLAs           | Created four SLAs, one for each priority                                                                          | Figure 4.03b         |
| Knowledge base | Wrote one article from the solved password reset ticket                                                           | Figure 4.04          |

### Evidence

*Figure 4.01 : The technician’s profile next to a normal user’s Self-Service profile*
![The technician’s profile next to a normal user’s Self-Service profile ](images/TKT-4-01-profiles.png)

*Figure 4.02 : The groups Support L1 and Support L2*
![The groups Support L1 and Support L2 ](images/TKT-4-02-support-groups.png)

*Figure 4.03a : The ticket categories*
![The ticket categories ](images/TKT-4-03a-categories.png)

*Figure 4.03b : The SLAs*
![the SLAs ](images/TKT-4-03b-slas.png)

*Figure 4.04 : The Knowledge base for password reset ticket*
![The Knowledge base for password reset ticket ](images/TKT-4-04-Knowledge-base-password-reset.png)

## 5. Ticket simulation

I ran five tickets from open to closed. Each one was opened by a user, assigned to a technician, commented, solved and closed. The tickets are simulated scenarios and the results describe the steps a technician would take.

| #   | Ticket                 | Category             | Priority | Opened by    | Result                                                                  | Total duration |
| --- | ---------------------- | -------------------- | -------- | ------------ | ----------------------------------------------------------------------- | -------------- |
| 1   | Password reset         | Account and password | High     | Amrani Rayan | Password reset in AD (`DC01`), user verified login; KB article linked   | 10 min         |
| 2   | Printer Issue          | Hardware             | Medium   | Amrani Rayan | Restarted Print Spooler and cleared stuck queue; test page printed      | 30 min         |
| 3   | Shared Drive Access    | Network              | Medium   | Cherif Walid | Reconnected mapped drive to file server; access verified                | 20 min         |
| 4   | Slow PC                | Hardware             | Low      | Haddad Karim | Closed high-CPU startup apps, cleared temp files; performance restored  | 40 min         |
| 5   | New Starter Onboarding | Account and password | Medium   | Haddad Karim | Created AD account, added to role groups, assigned workstation & access | 1 hour         |

**Escalation :** the new starter ticket was escalated because the account setup needed more than first-level permissions: the follow-up says FS01 share access and GPO setup need L2 permissions. The ticket was assigned to the group Support L2, which solved and closed it. The Historical tab lists each step with its date and user.

### Evidence

*Figure 5.01 : The ticket list with the five tickets and their statuses*
![The ticket list with the five tickets and their statuses ](images/TKT-5-01-ticket-list.png)

*Figure 5.02 : One ticket with its full history: assignment, comment and solution*
![One ticket with its full history: assignment, comment and solution ](images/TKT-5-02-ticket-detail.png)

*Figure 5.03 : The new starter onboarding ticket escalated from Support L1 to Support L2*
![The escalated ticket history ](images/TKT-5-03-ticket-escalation.png)

## 6. Break and fix log

Two problems came up during the build and three I caused on purpose.

| Issue                                                    | Symptom I saw                                                                                                                                                             | How I diagnosed it                                                                                                                                                                                                               | The root cause of it                                                                                                                                                                           | How I fixed it                                                                                                                                                            | Screenshot and proof                                                     |
| -------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| 1. Found while building: no internet from GLPI01         | GLPI01 could not reach the internet: TCP 443 to 8.8.8.8 returned `Connection refused`, while the DCs on the same network had internet. Nothing appeared in FW01 Live View | Tested by IP to rule out DNS. Live View and a packet capture on FW01 stayed empty. Compared the gateway MAC from `ip neigh show 192.168.100.1` with FW01’s SERVERS MAC: they differed. Then read `virsh net-dumpxml lab-servers` | The `lab-servers` libvirt network gave the host bridge `virbr-servers` the address 192.168.100.1, the same as FW01. The host answered the ARP request for the gateway and rejected the traffic | Removed the `<ip>` block with `virsh net-edit`, restarted the network, then the VMs                                                                                       | Figure 6.01a<br><br>Figure 6.01b<br><br>Figure 6.01c<br><br>Figure 6.01d |
| 2. `svc-glpi` password changed in AD only                | The LDAP connection test and AD sign-in failed                                                                                                                            | Ran the LDAP test in GLPI and compared the time with the password change in AD                                                                                                                                                   | GLPI still held the old password for the service account                                                                                                                                       | Entered the new password in the GLPI LDAP directory and tested again                                                                                                      | Figure 6.02                                                              |
| 3. USERS rule for GLPI disabled on FW01                  | `https://glpi.lab.local` timed out from the client                                                                                                                        | Opened Live View on FW01 filtered on the client address                                                                                                                                                                          | The pass rule for TCP 80 and 443 was disabled, so the default deny blocked the traffic                                                                                                         | Re-enabled the rule and applied the changes                                                                                                                               | Figure 6.03                                                              |
| 4. Database service stopped on GLPI01                    | GLPI showed a database connection error page instead of the login page                                                                                                    | Compared the page with the web server state and checked the MariaDB service                                                                                                                                                      | The database service was not running, so GLPI could not connect                                                                                                                                | Started the MariaDB service                                                                                                                                               | Figure 6.04                                                              |
| 5. Found while installing: installer write access denied | The GLPI installer said `Write access denied` for `/etc/glpi/config_db.php` and `/etc/glpi/glpicrypt.key`, although `/etc/glpi` was owned by `www-data`                   | Checked permissions with `ls -la /etc/glpi`, confirmed the Apache workers ran as `www-data`, then read the unit with `systemctl cat apache2.service`                                                                             | The Apache unit had `ProtectSystem=full`, which makes `/etc` read-only for the service, and `/etc/glpi` was not in `ReadWritePaths`                                                            | Added a drop-in file `/etc/systemd/system/apache2.service.d/glpi.conf` with `ReadWritePaths=/etc/glpi /var/lib/glpi /var/log/glpi`, reloaded systemd and restarted Apache | Figure 6.05a<br><br>Figure 6.05b                                         |

### Evidence

*Figure 6.01a : GLPI01 cannot reach the internet: `apt update` fails and the port test to 8.8.8.8 on 443 returns `Connection refused`*
![GLPI01 cannot reach the internet ](images/TKT-6-01a-symptom.png)

*Figure 6.01b : The cause on the host: `lab-servers` defines the address 192.168.100.1, so `virbr-servers` holds the same address as FW01*
![The cause on the host ](images/TKT-6-01b-host-ip-conflict.png)

*Figure 6.01c : After the fix: the port test is open and `apt update` reaches the Ubuntu servers*  
![the port test is open and `apt update` reaches the Ubuntu servers ](images/TKT-6-01c-fixed.png)

*Figure 6.01d : The corrected network: `lab-servers` has no `<ip>` block and `virbr-servers` has no address*
![The corrected network ](images/TKT-6-01d-network-corrected.png)

*Figure 6.02 : The LDAP test fails after the password change*
![The LDAP test fails after the password change ](images/TKT-6-02-ldap-fail.png)

*Figure 6.03 : Live View shows the client’s web traffic blocked*
![Live View shows the client’s web traffic blocked ](images/TKT-6-03-liveview-block.png)

*Figure 6.04 : GLPI database error page*
![GLPI database error page](images/TKT-6-04-db-error.png)

*Figure 6.05a : The installer error for `/etc/glpi`*
![The installer error for `/etc/glpi` ](images/TKT-6-05a-installer-write-denied.png)

*Figure 6.05b : The installer loaded successfully after the fix*
![The installer loaded successfully after the fix ](images/TKT-6-05b-installer-write-loaded.png)

The drop-in file that fixed row 5:

```ini
[Service]
ReadWritePaths=/etc/glpi /var/lib/glpi /var/log/glpi
```

## Lessons learned

**The hardest failure to diagnose, and the clue that solved it :**
`GLPI01` had no internet during setup despite valid IP and gateway settings—`sudo apt update` failed, reaching `8.8.8.8` returned connection refused, and the firewall live view showed no traffic from `GLPI01`. The clue that solved it was a MAC address mismatch between the gateway and the lab server, which led me to inspect the libvirt network XML and discover a stray IP block; removing it and restarting the network restored connectivity immediately.

**One thing I would build differently if I started again :**
I would set up the host bridge addressing on `lab-servers` properly from the very beginning, keeping `virbr-servers` without an `<ip>` block so it doesn't conflict with FW01, and double-checking each libvirt network XML so no stray IP block slips in. That simple upfront check would have prevented the gateway MAC mismatch and saved hours of troubleshooting the `GLPI01` internet outage.

**One thing I now check first when something does not work :**
For server-side issues, I now check what the service's `systemd` unit permits and is configured to run before chasing deeper causes; for connectivity problems, I go straight to the firewall's live view to verify whether traffic is actually leaving the host and where it's being dropped.

## Next phases

The file server and backup lab uses the same SERVERS segment, and its backup can also protect the GLPI database. The security lab reuses the GLPI tickets to record its findings.
