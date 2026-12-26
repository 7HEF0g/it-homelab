# IT Home Lab: An Enterprise-Style Environment (`lab.local`)

I built and ran a small company's IT environment on KVM instead of six separate exercises. One Active Directory domain is the identity layer, and every other lab plugs into it: networking, ticketing, file server and backup, cloud identity and security hygiene.

**Status:** Phase 0 (Active Directory), Phase 1 (network) and Phase 2 (ticketing) are complete and documented. The other phases are in progress, and their status is listed below.

---

## Quick links

- [Active Directory lab write-up](docs/01-active-directory.md) (screenshots, proof, break/fix log)
- [Network lab write-up](docs/02-network.md) (OPNsense, segments, firewall rules, break/fix log)
- [Ticketing lab write-up](docs/03-ticketing.md) (GLPI help desk with AD login, SLAs, escalation, break/fix log)
- Break/fix logs: [Active Directory](docs/01-active-directory.md#5-break-and-fix-log), [network](docs/02-network.md#4-break-and-fix-log) and [ticketing](docs/03-ticketing.md#6-break-and-fix-log)

---

## Progress

| Phase | Lab | Status | Write-up |
| --- | --- | --- | --- |
| 0 | Active Directory (domain, users, GPO, file shares, recovery) | Complete | [docs/01-active-directory.md](docs/01-active-directory.md) |
| 1 | Network and troubleshooting (router, segments, firewall, DHCP relay) | Complete | [docs/02-network.md](docs/02-network.md) |
| 2 | Ticketing system (GLPI with AD login) | Complete | [docs/03-ticketing.md](docs/03-ticketing.md) |
| 3 | File server and backup restore | Planned | |
| 4 | Microsoft 365 / Google Workspace (identity sync, MFA) | Planned | |
| 5 | Security hygiene (hardening, audit, detection) | Planned | |

I update this table as each phase is finished and tested. A phase is marked complete only when it has screenshots, proof and tickets in its write-up.

---

## Environment

| Item | Detail |
| --- | --- |
| Hypervisor | KVM with libvirt on Pop!_OS |
| Host | Ryzen 5 PRO 5655G, 16 GB RAM, 256 GB SSD |
| Domain | `lab.local` |

| Machine | Role | OS | IP address | RAM / disk |
| --- | --- | --- | --- | --- |
| FW01 | Router, firewall, DHCP relay | OPNsense | One address per segment (see below) | 2 GB / 10 GB |
| DC01 | Domain controller: AD DS, DNS, DHCP | Windows Server 2022 Standard (Evaluation) | 192.168.100.10 | 2 GB / 40 GB |
| DC02 | Second domain controller (replication and failover test) | Windows Server 2022 Standard (Evaluation) | 192.168.100.20 | 1.5 GB / 20 GB |
| FS01 | File server: HR, IT and Sales shares | Windows Server 2022 Standard (Evaluation) | 192.168.100.30 | 2 GB / 20 GB |
| GLPI01 | Help desk: GLPI 12.0.3 on Apache, PHP and MariaDB | Ubuntu Server 26.04.1 LTS | 192.168.100.40 | 2 GB / 20 GB |
| Client | Domain-joined workstation | Windows 10 | DHCP from DC01 (Users segment) | 3 GB / 30 GB |

### Network (Phase 1)

FW01 sits between the segments. Its WAN is on the libvirt NAT network, and every internal segment is an isolated libvirt network, so all traffic between segments passes through FW01 and the firewall rules are enforced.

| Segment | libvirt network | Subnet | FW01 address | Purpose |
| --- | --- | --- | --- | --- |
| WAN | `default` (NAT) | 192.168.122.0/24 | DHCP from the host | Internet access for the lab |
| Management | `lab-mgmt` | 10.10.10.0/24 | 10.10.10.1 | Router admin from the host |
| Servers | `lab-servers` | 192.168.100.0/24 | 192.168.100.1 | Domain controllers, file server and help desk |
| Users | `lab-users` | 10.10.30.0/24 | 10.10.30.1 | Windows clients (DHCP relayed to DC01) |
| Guest | `lab-guest` | 10.10.40.0/24 | 10.10.40.1 | Untrusted test devices |

```mermaid
flowchart TB
    Internet((Internet)) --- Host[Pop!_OS host]
    Host --- WAN[libvirt default NAT]
    WAN --- FW01[FW01 OPNsense]
    FW01 --- MGMT[MGMT 10.10.10.0/24]
    FW01 --- SRV[SERVERS 192.168.100.0/24<br/>DC01 DC02 FS01 GLPI01]
    FW01 --- USR[USERS 10.10.30.0/24<br/>Win10 client]
    FW01 --- GST[GUEST 10.10.40.0/24]
```

---

## What I built

### Phase 0: Active Directory

- Promoted a domain controller and created the `lab.local` domain, with static addressing, DNS and a DHCP scope (including one reservation).
- Joined a Windows 10 client to the domain and signed in with domain users.
- Built OUs under a `Labusers` OU that mirror a company (HR, IT, Sales), with an `HR-team` security group, created users by hand and 10 users in bulk from a CSV with PowerShell, and gave access to groups only.
- Practised the weekly help desk tasks: password resets with forced change, lockout and unlock, disable and re-enable, and account expiry for temporary staff.
- Wrote Group Policy for password and lockout rules, drive mapping, a shared printer, a wallpaper and restrictions for standard users. Tested inheritance and a conflict between two GPOs, and used Group Policy Results to explain a policy that did not apply.
- Created department shares with share and NTFS permissions, proved that a user from one department cannot open another department's folder, and checked results with the Effective Access tab.
- Delegated password resets to the IT-team group (least privilege), enabled the AD Recycle Bin, took a System State backup, added a second domain controller and tested login with the first one off, and managed the domain from a client with RSAT.

### Phase 1: Network and troubleshooting

- Built FW01, an OPNsense VM with five virtio network cards, one per segment, and four isolated libvirt networks plus the NAT network for its WAN.
- Moved DC01, DC02 and FS01 onto a new `lab-servers` network without changing their addresses, pointed their gateway at FW01, and confirmed replication still worked.
- Created a DHCP scope on DC01 for the Users segment and relayed it through FW01, then moved the client and cleaned stale DNS records, added a reverse zone and registered the new subnets in AD Sites and Services.
- Wrote firewall rules per segment with aliases for the AD ports and the domain controllers: the client can log in, open shares and browse, and guests are isolated from every internal network.
- Tested the result with an eight-case test matrix, and used the OPNsense Live View to see which rule allowed or blocked each connection.

### Phase 2: Ticketing

- Built GLPI01 on Ubuntu Server with Apache, PHP and MariaDB, hardened the database by hand (the secure script did not run) and ran the GLPI installer.
- Made GLPI reachable from the Users segment through a firewall rule and a DNS record, and secured it with HTTPS using a self-signed certificate created with `openssl` and trusted on the client.
- Connected GLPI to Active Directory over LDAP with a read-only service account, imported users from the HR, IT and Sales OUs and signed in with AD passwords.
- Set up the help desk: Technician and Self-Service profiles, Support L1 and Support L2 groups, ticket categories, four SLAs (one per priority) and a knowledge base article.
- Ran five tickets from open to closed with different users and priorities, recorded the total duration of each, and escalated the new starter ticket from Support L1 to Support L2.
- Logged five problems found or caused during the build, including a libvirt bridge address that clashed with the firewall and an Apache systemd sandbox that blocked the installer.

---

## Break/fix scenarios

Each failure was caused on purpose or found while building, then diagnosed, fixed and verified. The full write-ups with screenshots are in the [AD write-up](docs/01-active-directory.md#5-break-and-fix-log), the [network write-up](docs/02-network.md#4-break-and-fix-log) and the [ticketing write-up](docs/03-ticketing.md#6-break-and-fix-log).

### Phase 0: Active Directory

| Failure | Symptom | Root cause | Fix |
| --- | --- | --- | --- |
| Client cannot join the domain | Domain controller could not be contacted | Client DNS pointed to the router | Set DNS to the DC |
| User cannot log in | "Account disabled" message | Account was disabled | Checked with `Get-ADUser`, enabled with `Enable-ADAccount` |
| GPO does not apply | USB block missing for one department | Security filtering excluded the Sales-team | Added the group to security filtering, `gpupdate /force`, checked `gpresult /r` |
| Share access denied | "Access is denied" | User not in the right group | Added to the group, logged off and on |
| Domain controller offline | New logins and shares fail | Single DC | Started the DC; added a second DC and tested login with DC01 off |
| DC replication failure | `repadmin /showrepl` reported a DNS lookup failure | Stale DNS records after IP changes | Removed old A records, checked with `dcdiag /q`, forced `repadmin /syncall /AdeP`, confirmed with `repadmin /replsummary` |

### Phase 1: Network

| Failure | Symptom | Root cause | Fix |
| --- | --- | --- | --- |
| Wrong gateway on the client | Client reaches 10.10.30.x but not DC01 or the internet | Gateway set to 10.10.30.5 instead of FW01 | Set the gateway to the FW01 Users address, checked with `ipconfig /all` |
| DHCP relay disabled | Client gets a 169.254.x.x address | DHCP relay service off on FW01 | Re-enabled the relay and renewed the lease |
| Block rule above the AD pass rule | Most Users traffic blocked | Rule order on the Users interface | Moved the block rule below the AD rule, confirmed in Live View |
| Guest isolation rule disabled | Guest device reaches internal networks | Block rule for private networks was disabled | Re-enabled the rule |
| RPC ports blocked | `gpupdate /force` fails and `gpmc.msc` will not open | `AD_Ports` alias missing 49152-65535 | Added the dynamic RPC range to the alias |

### Phase 2: Ticketing

| Failure | Symptom | Root cause | Fix |
| --- | --- | --- | --- |
| No internet from GLPI01 (found while building) | `Connection refused` to the internet while the DCs worked, nothing in FW01 Live View | The libvirt `lab-servers` network gave the host bridge the same address as FW01, so the host answered for the gateway | Removed the `<ip>` block with `virsh net-edit`, restarted the network and the VMs |
| `svc-glpi` password changed in AD only | LDAP test and AD sign-in failed | GLPI still held the old password | Updated the password in the GLPI LDAP directory |
| USERS rule for GLPI disabled | GLPI timed out from the client | Default deny blocked the traffic | Found the block in Live View, re-enabled the rule |
| Database service stopped | GLPI showed a database error page | MariaDB was not running | Started the service |
| Installer write access denied (found while installing) | `Write access denied` for `/etc/glpi` although `www-data` owned it | Apache's systemd unit had `ProtectSystem=full` and `/etc/glpi` was not in `ReadWritePaths` | Added a drop-in file with `ReadWritePaths` and restarted Apache |

---

## Skills shown

Active Directory administration, DNS and DHCP, Group Policy, NTFS and share permissions, PowerShell automation, backup and recovery basics, least-privilege delegation, network segmentation, OPNsense firewall rules, DHCP relay, firewall log analysis, KVM and libvirt networking, GLPI help desk administration (LDAP login, profiles, SLAs, escalation), Linux web stack with Apache, PHP and MariaDB, self-signed TLS, systemd service troubleshooting, structured troubleshooting and documentation.

---

## Repository layout

```
it-homelab/
├── README.md
├── .gitignore
├── docs/
│   ├── 01-active-directory.md
│   ├── 02-network.md
│   ├── 03-ticketing.md
│   └── images/            screenshots
└── scripts/
    ├── create-users-from-csv.ps1
    └── users.sample.csv
```

---

## Notes

- This is a lab built for learning. All names, users and passwords are fictional, and no real credentials appear in this repository.
- The OPNsense configuration export is not published because it contains secrets.
- Phases marked "Planned" are not done yet and are listed so the full scope is clear.

## Author & Contact

**Omar Ben Abdelaziz Adafer** · [LinkedIn](https://www.linkedin.com/in/omar-ben-abdelaziz-adafer/)
