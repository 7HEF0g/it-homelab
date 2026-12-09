# IT Home Lab: An Enterprise-Style Environment (`lab.local`)

I built and ran a small company's IT environment on KVM instead of six separate exercises. One Active Directory domain is the identity layer, and every other lab plugs into it: networking, ticketing, file server and backup, cloud identity and security hygiene.

**Status:** Phase 0 (Active Directory) is complete and documented. The other phases are in progress, and their status is listed below.

---

## Quick links

- [Active Directory lab write-up](docs/01-active-directory.md) (screenshots, proof, break/fix log)
- [Break/fix log](docs/01-active-directory.md#5-break-and-fix-log)

---

## Progress

| Phase | Lab | Status | Write-up |
| --- | --- | --- | --- |
| 0 | Active Directory (domain, users, GPO, file shares, recovery) | Complete | [docs/01-active-directory.md](docs/01-active-directory.md) |
| 1 | Network and troubleshooting (router, segments, DHCP relay) | Planned | |
| 2 | Ticketing system (GLPI with AD login) | Planned | |
| 3 | File server and backup restore | Planned | |
| 4 | Microsoft 365 / Google Workspace (identity sync, MFA) | Planned | |
| 5 | Security hygiene (hardening, audit, detection) | Planned | |

I update this table as each phase is finished and tested. A phase is marked complete only when it has screenshots, proof and tickets in its write-up.

---

## Environment

| Item | Detail |
| --- | --- |
| Hypervisor | KVM with libvirt on Pop!_OS |
| Host | Ryzen 5 PRO 5650G, 16 GB RAM, 256 GB SSD |
| Domain | `lab.local` |

| Machine | Role | OS | IP address | RAM / disk |
| --- | --- | --- | --- | --- |
| DC01 | Domain controller: AD DS, DNS, DHCP | Windows Server 2022 Standard (Evaluation) | 192.168.100.10 | 2 GB / 40 GB |
| DC02 | Second domain controller (replication and failover test) | Windows Server 2022 Standard (Evaluation) | 192.168.100.20 | 1.5 GB / 20 GB |
| FS01 | File server: HR, IT and Sales shares | Windows Server 2022 Standard (Evaluation) | 192.168.100.30 | 2 GB / 20 GB |
| Client | Domain-joined workstation | Windows 10 | DHCP (one reserved) | 3 GB / 30 GB |

### Target network (Phase 1, planned)

The current lab runs on `192.168.100.0/24`. In Phase 1 this range becomes the Servers segment, and the other segments are added around it. The ranges below are the plan and may change.

| Segment | Subnet | Purpose |
| --- | --- | --- |
| Management | 10.10.10.0/24 | Router admin, RSAT workstation |
| Servers | 192.168.100.0/24 (existing) | Domain controllers, file server, ticketing |
| Users | 10.10.30.0/24 | Windows clients |
| Guest | 10.10.40.0/24 | Untrusted test devices |

---

## What I built (Phase 0: Active Directory)

- Promoted a domain controller and created the `lab.local` domain, with static addressing, DNS and a DHCP scope (including one reservation).
- Joined a Windows 10 client to the domain and signed in with domain users.
- Built OUs under a `Labusers` OU that mirror a company (HR, IT, Sales), with an `HR-team` security group, created users by hand and 10 users in bulk from a CSV with PowerShell, and gave access to groups only.
- Practised the weekly help desk tasks: password resets with forced change, lockout and unlock, disable and re-enable, and account expiry for temporary staff.
- Wrote Group Policy for password and lockout rules, drive mapping, a shared printer, a wallpaper and restrictions for standard users. Tested inheritance and a conflict between two GPOs, and used Group Policy Results to explain a policy that did not apply.
- Created department shares with share and NTFS permissions, proved that a user from one department cannot open another department's folder, and checked results with the Effective Access tab.
- Delegated password resets to the IT-team group (least privilege), enabled the AD Recycle Bin, took a System State backup, added a second domain controller and tested login with the first one off, and managed the domain from a client with RSAT.

---

## Break/fix scenarios

Each failure was caused on purpose, diagnosed, fixed and verified. The full write-ups with screenshots are in the [AD write-up](docs/01-active-directory.md#5-break-and-fix-log).

| Failure | Symptom | Root cause | Fix |
| --- | --- | --- | --- |
| Client cannot join the domain | Domain controller could not be contacted | Client DNS pointed to the router | Set DNS to the DC |
| User cannot log in | "Account disabled" message | Account was disabled | Checked with `Get-ADUser`, enabled with `Enable-ADAccount` |
| GPO does not apply | USB block missing for one department | Security filtering excluded the Sales-team | Added the group to security filtering, `gpupdate /force`, checked `gpresult /r` |
| Share access denied | "Access is denied" | User not in the right group | Added to the group, logged off and on |
| Domain controller offline | New logins and shares fail | Single DC | Started the DC; added a second DC and tested login with DC01 off |
| DC replication failure | `repadmin /showrepl` reported a DNS lookup failure | Stale DNS records after IP changes | Removed old A records, checked with `dcdiag /q`, forced `repadmin /syncall /AdeP`, confirmed with `repadmin /replsummary` |

---

## Skills shown

Active Directory administration, DNS and DHCP, Group Policy, NTFS and share permissions, PowerShell automation, backup and recovery basics, least-privilege delegation, KVM virtualization, structured troubleshooting and documentation.

---

## Repository layout

```
it-homelab/
├── README.md
├── .gitignore
├── docs/
│   ├── 01-active-directory.md
│   └── images/            screenshots
└── scripts/
    ├── create-users-from-csv.ps1
    └── users.sample.csv
```
 
---


## Notes

- This is a lab built for learning. All names, users and passwords are fictional, and no real credentials appear in this repository.
- Phases marked "Planned" are not done yet and are listed so the full scope is clear.

## Author & Contact 

**Omar Ben Abdelaziz Adafer** · [LinkedIn](https://www.linkedin.com/in/omar-ben-abdelaziz-adafer/)