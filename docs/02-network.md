# Network Lab Documentation: lab.local segmentation with OPNsense
Omar Ben Abdelaziz Adafer, December 2026

## Overview and environment

I put the lab.local domain behind an OPNsense router (FW01), split it into four network segments and controlled the traffic between them with firewall rules. I tested each item, and broke several on purpose. This lab is the network layer for the ticketing, file server and backup, cloud identity and security labs that follow.

| Machine | Role | OS | RAM / disk |
| --- | --- | --- | --- |
| FW01 | Router, firewall, DHCP relay | OPNsense | 2 GB / 10 GB |
| DC01 | Domain controller: AD DS, DNS, DHCP | Windows Server 2022 Standard Evaluation | 2 GB / 40 GB |
| DC02 | Second domain controller | Windows Server 2022 Standard Evaluation | 1.5 GB / 20 GB |
| FS01 | HR, IT and Sales shares | Windows Server 2022 Standard Evaluation | 2 GB / 20 GB |
| Client | Domain-joined workstation | Windows 10 | 3 GB / 30 GB |

| Segment | libvirt network | Subnet | FW01 address | Addressing | Members |
| --- | --- | --- | --- | --- | --- |
| WAN | `default` (NAT) | 192.168.122.0/24 | DHCP from the host | DHCP | FW01 |
| MGMT | `lab-mgmt` (isolated) | 10.10.10.0/24 | 10.10.10.1 | Static | Host 10.10.10.254, FW01 web UI |
| SERVERS | `lab-servers` (isolated) | 192.168.100.0/24 | 192.168.100.1 | Static | DC01 .10, DC02 .20, FS01 .30 |
| USERS | `lab-users` (isolated) | 10.10.30.0/24 | 10.10.30.1 | DHCP from DC01 through relay on FW01 | Windows 10 client |
| GUEST | `lab-guest` (isolated) | 10.10.40.0/24 | 10.10.40.1 | DHCP on FW01 | Test device |

```mermaid
flowchart TB
    Internet((Internet)) --- Host[Pop!_OS host]
    Host --- WAN[libvirt default NAT]
    WAN --- FW01[FW01 OPNsense]
    FW01 --- MGMT[MGMT 10.10.10.0/24]
    FW01 --- SRV[SERVERS 192.168.100.0/24<br/>DC01 DC02 FS01]
    FW01 --- USR[USERS 10.10.30.0/24<br/>Win10 client]
    FW01 --- GST[GUEST 10.10.40.0/24]
```


Hypervisor: KVM with libvirt on Pop!\_OS, 16 GB RAM, Ryzen 5 PRO 5650G.

## 0. Baseline before any change

Before touching the network I took snapshots and recorded the working state, so every later failure could be compared with a known good baseline.

| Checklist item           | What I did                                                                              | Screenshot and proof |
| ------------------------ | --------------------------------------------------------------------------------------- | -------------------- |
| Snapshot every VM        | Shut down DC01, DC02, FS01 and the client and took a `pre-network-lab` snapshot of each | Figure 0.01          |
| Record the host networks | Ran `virsh net-list --all` and `virsh net-dumpxml default`                              | Figure 0.02          |
| Record DC01              | `ipconfig /all` and the DHCP scope                                                      | Figure 0.03          |
| Record the client        | `ipconfig /all` and `nltest /dsgetdc:lab.local`                                         | Figure 0.04          |

### Evidence

*Figure 0.01 : Pre-network-lab snapshot for each VM before the change*
![Pre-network lab snapshot for each VM ](images/NET-0-01-snapshots.png)

*Figure 0.02 : the existing networks and their state with the xml for default*
![`virsh net-list --all` showing the existing networks and their state  ](images/NET-0-02-virsh-net-list.png)

*Figure 0.03 : DC01 baseline: 192.168.100.10 and the DHCP scope*
![DC01 baseline: 192.168.100.10 and the DHCP scope ](images/NET-0-03-baseline-dc01.png)

*Figure 0.04 : Client baseline: the client finds DC01 before the change*
![the client currently finds DC01 ](images/NET-0-04-baseline-client.png)

## 1. Virtual networks and the OPNsense router

I created the isolated libvirt networks, built FW01 with one network card per segment, and checked that FW01 itself reaches the internet.

| Checklist item                              | What I did                                                                                                                                                 | Screenshot and proof |
| ------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------- |
| Isolated networks for MGMT, USERS and GUEST | Defined `lab-mgmt`, `lab-users` and `lab-guest` with `virsh net-define`, started them and set autostart. Only `lab-mgmt` has a host address (10.10.10.254) | Figure 1.01          |
| Network for the servers                     | Defined `lab-servers` with no host IP and no DHCP, so FW01 can own 192.168.100.1                                                                           | Figure 1.02          |
| Create FW01                                 | OPNsense ISO, 2 GB RAM, 2 vCPU, 10 GB thin qcow2, five virtio NICs: WAN, MGMT, SERVERS, USERS, GUEST                                                       | Figure 1.03          |
| Install and assign interfaces               | vtnet0 WAN, vtnet1 MGMT, vtnet2 SERVERS, vtnet3 USERS, vtnet4 GUEST, with the static addresses from the IP plan                                            | Figure 1.04          |
| Web UI and hardening                        | Opened https://10.10.10.1 from the host, changed the default password, set the hostname FW01 and domain lab.local.                                         | Figure 1.05          |
| FW01 reaches the internet                   | Pinged 1.1.1.1 with the Ping host option (7) in the FW01 console                                                                                           | Figure 1.06          |

### Evidence

*Figure 1.01 : All lab networks active with autostart enabled*
![All lab networks active with autostart enabled ](images/NET-1-01-net-list.png)

*Figure 1.02 : `lab-servers` XML: no `<forward>`, no `<ip>` and no `<dhcp>`*
![`lab-servers` XML: no `<forward>`, no `<ip>` and no `<dhcp>` ](images/NET-1-02-servers-net-xml.png)

*Figure 1.03 : FW01 hardware: five NICs in order, one for each segment*
![FW01 hardware: five NICs one for each segment ](images/NET-1-03-fw01-hardware.png)

*Figure 1.04 : FW01 console menu with all five interface addresses*
![FW01 console menu with all five interface addresses ](images/NET-1-04-fw01-console.png)

*Figure 1.05 : OPNsense dashboard with the interfaces up*
![OPNsense dashboard with the interfaces up ](images/NET-1-05-opnsense-dashboard.png)

*Figure 1.06 : FW01 pings 1.1.1.1 with the console's Ping host option*
![FW01 ping 1.1.1.1 from Ping host](images/NET-1-06-fw01-ping.png)

## 2. Firewall rules

OPNsense blocks traffic between segments by default and evaluates the rules of each interface from top to bottom, so the order matters. I built the rules before moving any VM behind FW01, and kept the anti-lockout rule on MGMT.

| Checklist item    | What I did                                                                                                                                      | Screenshot and proof |
| ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | -------------------- |
| Aliases           | Created `AD_Ports` (TCP and UDP 53, 88, 123, 135, 389, 445, 464, 636, 3268, 3269 and 49152-65535) and `DCs` (192.168.100.10 and 192.168.100.20) | Figure 2.01          |
| Rules for USERS   | Allowed DHCP relay, AD traffic to the DCs, file shares on FS01, web browsing and Ping for testing, and blocked all other private networks       | Figure 2.02          |
| Rules for GUEST   | Blocked all private networks and allowed only DNS and web traffic                                                                               | Figure 2.03          |
| Rules for SERVERS | Allowed DNS from the DCs to FW01, and web browsing                                                                                              | Figure 3.02b         |

| Interface | Order | Action | Source      | Destination         | Ports       | Purpose                  |
| --------- | ----- | ------ | ----------- | ------------------- | ----------- | ------------------------ |
| USERS     | 0     | Pass   | any         | USERS address       | UDP 67, 68  | DHCP relay to DC01       |
| USERS     | 1     | Pass   | USERS net   | DCs                 | AD\_Ports   | Domain login and DNS     |
| USERS     | 2     | Pass   | USERS net   | FS01 192.168.100.30 | TCP 445     | File shares              |
| USERS     | 3     | Pass   | USERS net   | any                 | any         | Ping test                |
| USERS     | 4     | Block  | USERS net   | RFC1918 networks    | any         | No other internal access |
| USERS     | 5     | Pass   | USERS net   | any                 | 80, 443     | Internet                 |
| GUEST     | 1     | Block  | GUEST net   | RFC1918 networks    | any         | Isolate guests           |
| GUEST     | 2     | Pass   | GUEST net   | any                 | 53, 80, 443 | Internet only            |
| MGMT      | 1     | Pass   | MGMT net    | any                 | any         | Admin access             |
| SERVERS   | 1     | Pass   | DCs         | This firewall       | 53          | DNS                      |
| SERVERS   | 2     | Pass   | SERVERS net | any                 | 80, 443     | Internet                 |

**Note :** The ping rule is a deliberate lab exception placed above the block rule, so ping works to every network for testing. In production it would be limited.

### Evidence

*Figure 2.01 : Aliases `AD_Ports` and `DCs`*
![Aliases `AD_Ports` and `DCs` ](images/NET-2-01-aliases.png)

*Figure 2.02 : Rule list of the USERS interface*
![Rule list of the USERS interface ](images/NET-2-02-rules-users.png)

*Figure 2.03 : Rule list of the GUEST interface*
![Rule list of the GUEST interface ](images/NET-2-03-rules-guest.png)

## 3. Move the lab behind the router and test it

I moved the servers first and the client last, and checked DNS and replication after every step. The servers kept their 192.168.100.x addresses, so only their network card and default gateway changed.

| Checklist item          | What I did                                                                                                                                                   | Screenshot and proof             |
| ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------------------- |
| Move the servers        | Attached DC01, DC02 and FS01 to `lab-servers` and set their default gateway to 192.168.100.1, keeping DNS on DC01 and DC02 (never on FW01)                   | Figure 3.01                      |
| DNS forwarding          | On FW01 forwarded lab.local to DC01, and added a rule on the SERVERS interface allowing DNS from the DCs to FW01, so DNS queries and replies are not dropped | Figure 3.02a<br><br>Figure 3.02b |
| Replication still works | Ran `repadmin /replsummary` on DC01                                                                                                                          | Figure 3.03                      |
| DHCP scope for USERS    | Created the scope 10.10.30.100 to 10.10.30.200 on DC01 with options 003 = 10.10.30.1, 006 = both DCs and 015 = lab.local                                     | Figure 3.04                      |
| DHCP relay              | Enabled DHCP relay on the USERS interface of FW01 pointing at DC01                                                                                           | Figure 3.05                      |
| Move the client         | Attached the client to `lab-users`, ran `ipconfig /release` and `/renew`, and recreated its DHCP reservation                                                 | Figure 3.06                      |
| Clean DNS               | Deleted stale A and PTR records for the client's old address and added a reverse zone for 10.10.30.0/24                                                      | Figure 3.07                      |
| AD Sites and Services   | Added the subnets 10.10.30.0/24 and 10.10.10.0/24 to the default site                                                                                        | Figure 3.08                      |
| Verify the client       | Ran `nltest /dsgetdc:lab.local`, logged in as a domain user and opened a web page                                                                            | Figure 3.09                      |

### Evidence

*Figure 3.01 : `ipconfig /all` on a server with gateway 192.168.100.1 and DNS 192.168.100.10 and .20*
![`ipconfig /all` on a server with gateway 192.168.100.1 and DNS 192.168.100.10 and .20 ](images/NET-3-01-server-gateway.png)

*Figure 3.02a : DNS forwarding configured on FW01*
![DNS forwarding configured on FW01 ](images/NET-3-02a-FW01-dns-forwarding.png)

*Figure 3.02b : Rule list of the SERVERS interface*
![Rule list of the SERVERS interface ](images/NET-3-02b-DNS-firewall-rule-DCs.png)

*Figure 3.03 : Replication summary with zero failures after the move*
![Replication summary with zero failures after the move ](images/NET-3-03-replication-after-move.png)

*Figure 3.04 : The DHCP scope and its options on DC01*
![The DHCP scope and its options on DC01 ](images/NET-3-04-DHCP-scope.png)

*Figure 3.05 : Enabled DHCP relay on the USERS interface*
![Enabled DHCP relay on the USERS interface ](images/NET-3-05-DHCP-relays.png)

*Figure 3.06 : The client has 10.10.30.100 address, gateway 10.10.30.1 and the DCs as DNS*
![The client has 10.10.30.100 address, gateway 10.10.30.1 and the DCs as DNS ](images/NET-3-06-client-lease.png)

*Figure 3.07 : DNS after cleanup: the new record and no stale entries*
![DNS after cleanup: the new record with no stale entries ](images/NET-3-07-dns-clean.png)

*Figure 3.08 : Subnets listed in AD Sites and Services*
![Subnets listed in AD Sites and Services ](images/NET-3-08-ad-subnets.png)

*Figure 3.09 : The client login as a domain user, finds the DC and loads a web page through FW01*
![The client finds the DC and loads a web page through FW01 ](images/NET-3-09-client-verified.png)

### Test matrix

I ran each test from the client or a guest device and recorded the result.

| Test                       | From         | To             | Expected                   | Result  |
| -------------------------- | ------------ | -------------- | -------------------------- | ------- |
| Domain login               | Client       | DC01           | Works                      | Works   |
| Open a file share          | Client       | FS01 445       | Works                      | Works   |
| RDP to a server            | Client       | DC01 3389      | Blocked                    | Blocked |
| Browse the web             | Client       | Internet       | Works                      | Works   |
| Reach the FW01 web UI      | Client       | 10.10.10.1     | Blocked                    | Blocked |
| Reach an internal host     | Guest device | 192.168.100.10 | Blocked                    | Blocked |
| Browse the web             | Guest device | Internet       | Works                      | Works   |
| Reach the lab from outside | Host         | 10.10.30.100   | Blocked (isolated network) | Blocked |

## 4. Break and fix log

For each failure I caused it on purpose, diagnosed it from the symptom alone and fixed it. None of these repeat the problems from the Active Directory lab.

| Failure I caused                         | Symptom I saw                                                                                                                     | How I diagnosed it                                                                                                                   | The root cause of it                                                                                          | How I fixed it                                                                                               | Screenshot and proof                                                                     |
| ---------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------- |
| Wrong gateway on the client (10.10.30.5) | A `USERS` subnet client can reach local `10.10.30.x` hosts but cannot reach `DC01` or the internet                                | Ran `ipconfig /all` on the client to check its IPv4 address and Default Gateway                                                      | The client was configured with `10.10.30.5` as its Default Gateway instead of the `FW01` `USERS` interface IP | Changed the client Default Gateway from `10.10.30.5` to the `FW01` `USERS` interface IP and applied settings | Figure 4.01a<br><br>Figure 4.01b                                                         |
| DHCP relay disabled on FW01              | A client on `USERS` subnet gets an APIPA address `169.254.244.60` and `ipconfig /release` + `ipconfig /renew` fails to get new IP | Ran `ipconfig /all` on the client to confirm that DHCP is enabled and check DHCRelay: Configuration                                  | The DHCP Relay service on `FW01` was disabled                                                                 | Re-enabled The DHCP Relay service on `FW01` and applied the configuration changes                            | Figure 4.02a<br><br>Figure 4.02b<br><br>Figure 3.05 (shows DHCP relays enabled as a fix) |
| Block rule above the AD pass rule        | Live firewall logs indicate that the majority of traffic on the USERS interface is being blocked                                  | Checked `FW01` filtered to the client IP and `192.168.100.10` to see which rule/action is matching                                   | A `Block` rule positioned above the Active Directory `Pass` rule on `FW01`                                    | Moved the `Block` rule below the AD `Pass` rule and applied the configuration changes                        | Figure 4.03a<br><br>Figure 4.03b                                                         |
| Guest isolation rule missing             | A client on `GUEST` subnet can reach internal RFC1918 subnets                                                                     | On a `GUEST` client, i ran `ping 192.168.100.10` and checked FW01 Live View to see if internal packets pass instead of being blocked | The `GUEST` interface `Block` rule that is targeting internal private networks was disabled                   | Re-enableed the block rule and applied the configuration changes to restore enforcement                      | Figure 4.04a<br><br>Figure 4.04b                                                         |
| RPC dynamic ports (49152-65535) blocked  | `gpupdate /force` fails on the client with name resolution and `gpmc.msc` fail to open RSAT console                               | Ran `nslookup` for DC01.lab.local and `Test-NetConnection` on `TCP 135` vs. a dynamic port (`49152-65535`)                           | The AD_Ports alias is misconfigured and missing the required RPC ports                                        | Updated the `AD_Ports` alias with the required RPC ports and applied the configuration changes               | Figure 4.05a <br><br>Figure 4.05b                                                        |

### Evidence

*Figure 4.01a : The wrong gateway with ping 192.168.100.10 failed*
![The wrong gateway with ping 192.168.100.10 failed ](images/NET-4-01a-wrong-gateway-pingDC-fail.png)

*Figure 4.01b : The correct gateway with ping 192.168.100.10 succeed*
![The correct gateway with ping 192.168.100.10 succeed ](images/NET-4-01b-correct-gateway-pingDC-succeed.png)

*Figure 4.02a : The DHCP Relay service on `FW01` was disabled*
![The DHCP relay disabled  ](images/NET-4-02a-DHCP-relay-disabled.png)

*Figure 4.02b :Client Missing DHCP Lease and gets an APIPA address `169.254.244.60` instead*
![Client Missing DHCP Lease  ](images/NET-4-02b-Missing-DHCP-lease.png)

*Figure 4.03a : The live view shows the traffic on the USERS interface is being blocked*
![The live view shows the traffic on the USERS interface is being blocked ](images/NET-4-03a-live-view-USERS-action-block.png)

*Figure 4.03b : The `block` rule above the AD `pass` rule in the USERS interface*
![The `block` rule above the AD `pass` rule ](images/NET-4-03b-firewall-rule-wrong-order.png)

*Figure 4.04a : The isolate guest rule disabled*
![The isolate guest rule disabled ](images/NET-4-04a-isolate-guest-disabled.png)

*Figure 4.04b : Live view shows internal traffic being blocked*
![Live view shows internal traffic blocked ](images/NET-4-04b-live-view-block-internal-subnets.png)

*Figure 4.05a : The misconfiguration of the AD_Ports alias : RPC ports missing*
![The misconfiguration of the AD_Ports used in the firewall rule ](images/NET-4-05a-misconfigured-rule.png)

*Figure 4.05b : `gpupdate/force` completed and the GPO management console load successfully*
![`gpupdate/force` completed and the GPO management console load successfully ](images/NET-4-05b-GPO-applied-RSAT-console-open.png)

## Lessons learned

**The hardest failure to diagnose, and the clue that solved it :**
The hardest failure to diagnose was a DNS problem. After I set Unbound on FW01 to forward lab.local to DC01, `nslookup` still did not resolve the domain. The forwarding settings were correct, so the problem was the traffic, not the configuration. The clue was Live View on FW01: it showed DNS traffic on port 53 from the domain controllers to FW01 being blocked on the SERVERS interface, which proved the firewall was the cause. I fixed it by adding a rule on the SERVERS interface that allows UDP and TCP port 53 from the DCs to FW01.

**Note :** Documented from an earlier build step without before/after captures; omitted from the main screenshot-backed break-and-fix table because re-testing later did not reproduce the exact block behavior under current client/DNS state.

**One thing I would build differently if I started again :**
I would write the firewall rules before moving any VM behind FW01. In my first plan the rules came after the move, but the move cannot be tested without them, so I had to change the order. I would also add a ping rule (ICMP) from the start. Without it, my ping tests, for example from the client to 1.1.1.1, were blocked by the default deny rule, so ping could not be used as a quick connectivity test.

**One thing I now check first when the network breaks, and why :**
When something breaks, I open Firewall, Log Files, Live View on FW01 first. It shows exactly what is being blocked, at what time, between which source and destination, and by which rule: the Label column names the rule that matched, or shows the default deny rule when none did. That tells me straight away whether the firewall is the cause or whether the problem is in DNS, DHCP or the client's settings.

## Next phases

The next phases build on this network: ticketing runs in the SERVERS segment behind the firewall rules, the file server and backup lab extends the shares reached through rule 2, and the security lab reuses FW01's logs and rules.
