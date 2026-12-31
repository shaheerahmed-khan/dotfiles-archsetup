# Cyber Lab — Arch Linux

Practice environment for **TryHackMe / HackTheBox / PortSwigger Academy / HackerOne**,
local vulnerable targets, and AD labs. Built so the whole thing is disposable and
cannot leak your real traffic.

Managed by one command: `cyberlab` (`~/dotfiles-archsetup/cyber/bin/cyberlab`) — renamed from `lab`, which was shadowing the AI-OS learning engine.

---

## 1. Security model (why it is built this way)

| Boundary | Mechanism | Guarantee |
| --- | --- | --- |
| **Network** | `cyber-range` has **no `<forward>`** element | Guests reach each other on `10.10.10.0/24` and **nothing else** — no internet, no LAN |
| **UFW** | `DEFAULT_FORWARD_POLICY="DROP"`, zero lab forward rules | Even a libvirt bug cannot NAT a guest outward |
| **VM egress** | opt-in only, `cyberlab vpn route up` | Opens `vibr-cyber` → tunnel + MASQUERADE and drops everything else leaving the bridge. `vpn route down` restores the air gap; nothing is open when it is not running |
| **Template** | `debian12-base.qcow2` is `0444` | No VM can corrupt the golden image |
| **Storage** | One qcow2 overlay per VM (copy-on-write) | `cyberlab destroy` = gone, no residue |
| **VPN** | Tunnel runs **inside a container** | Host routing is never modified → a dropped tunnel cannot leak your real IP |
| **Execution** | Tools in container, untrusted payloads in a VM | Hostile binaries hit a kernel boundary, not your Arch install |

**The honest trade-off:** the attack *container* shares your host kernel. That is fine
for scanning, web testing and proxying against remote targets. Anything you would not
run directly on Arch — an unknown payload, a Windows/AD exploit, a malicious binary
you pulled from a target — goes in a **VM**, which is the actual kernel boundary.

---

## 2. One-time setup (the only step needing root)

```bash
cd ~/dotfiles-archsetup/cyber
./bootstrap.sh --dry-run     # preview every change
pkexec ./bootstrap.sh        # apply (polkit prompt — never sudo)
newgrp libvirt               # or log out/in
```

`bootstrap.sh` is idempotent and does exactly this:

1. Deletes the stale, `netns-immutable` `vibr-cyber` bridge that blocked libvirt.
2. Removes leftover UFW rules for dead bridges (`vibr0`, `virbr0`) — **including two
   route rules that forwarded lab traffic out to the real LAN**
   (`-A ufw-user-forward -i virbr0 -o wlan0 -j ACCEPT` and `... -i vibr0 -o 192.168.100.148`).
   These defeated the air-gap and are the main thing this cleanup fixes.
3. Makes `/var/lib/libvirt/images` `root:libvirt 2775` → you create overlays **without root**.
4. Re-locks the base image at `0444`.
5. Deletes orphan overlays with no matching domain.
6. Starts `cyber-range` and asserts it has no `<forward>`.
7. Installs tooling from `etc/packages.txt` (repo via pacman, AUR via yay).

---

## 3. Daily use

```bash
cyberlab doctor              # health check — run this first if anything feels off
cyberlab build-kali          # one-time: build the attack image with tools baked in
cyberlab up                  # range + attack shell
cyberlab shell               # Kali attack container, work dir mounted at /work
cyberlab ls                  # VMs, state, IP, disk usage
cyberlab clean               # stop everything, remove orphans
```

`cyberlab build-kali` exists because the upstream Kali image is nearly empty (no `ip`,
no `nmap`) **and** because tools cannot be installed at runtime while the VPN
killswitch is on — inside the tunnel there is no default route. Baking the
toolset into a local image (`localhost/lab-kali`) avoids both problems.

### Installing, updating and upgrading tools

```bash
cyberlab pkgs install <pkg> [pkg...]   # add tools, committed into the image
cyberlab pkgs update                   # apt-get upgrade inside the image
cyberlab pkgs list                     # what is installed
cyberlab rebuild                       # rebuild from latest kali-rolling (--pull=always)
```

These run in a **throwaway container on `pasta`** (host internet) and commit the
result back into `localhost/lab-kali`, so they work whether the VPN is up or
down — the killswitch only affects the tunnel container's namespace. After a
change the old shell is removed automatically; the next `cyberlab shell` uses the new
image.

Note `podman` refuses to remove a container whose network namespace is in use,
so `cyberlab vpn down` deletes the attack shell first — that is why the shell is
recreated after toggling the VPN.

### Remote platforms (THM / HTB)
```bash
cyberlab vpn up                                   # starts tunnel inside a container
cyberlab vpn status                               # shows tun0 + confirms the killswitch
cyberlab shell                                    # rebuild shell bound to the tunnel
cyberlab vpn down
```

`cyberlab vpn status` prints `killswitch active: no default route` when healthy. If it
ever prints `LEAK RISK`, stop and fix before attacking.

Four things make this work and are easy to break later:

- **`--disable-dco`** — openvpn ≥ 2.6 defaults to the ovpn-dco kernel offload,
  which a rootless container cannot program (`dco_new_peer: Operation not
  permitted`), so the tunnel silently never comes up. See `etc/vpn-start.sh`.
- **Route-based killswitch** — after the handshake the container deletes its
  default route and keeps only a `/32` to the VPN server for reconnects. With no
  default route, a dropped tunnel has nowhere to leak to. The IPv6 default
  route (installed by router advertisement) is deleted too — the killswitch
  used to be IPv4-only, which left an IPv6 escape hatch.
- **DNS exception** — deleting the default route also kills every resolver in
  `/etc/resolv.conf`, so anything that resolves a name hangs (nmap reverse
  lookups, curl, msf). Neither HTB nor THM pushes a DNS server and their
  tunnels do not forward internet, so `vpn-start.sh` pins ONLY the resolver IPs
  to the original gateway after tearing the default route down. Target traffic
  still has no route to leak through. The resolvers' own queries are visible to
  your ISP — that is the trade this makes.
- **`--mssfix 1320`** — THM pushes `mssfix 1320`, and OpenVPN 2.7 refuses to
  import it (`Options error: option 'mssfix' cannot be used in this context
  [PUSH-OPTIONS]`). The handshake still completes, so nothing looks broken —
  but MSS clamping is silently never applied and TCP stalls on large packets
  inside the tunnel (pages hang, ssh freezes mid-session). Setting the flag
  locally, where it is allowed, is the fix.
`cyberlab vpn up` uses `~/vpn/ap-south-1-0xphoenixsynthwave-regular.ovpn` by default;
pass another file: `cyberlab vpn up ~/vpn/htb-eu.ovpn`.

If `cyberlab shell` already existed before the tunnel, recreate it so it joins the
tunnel's network namespace:
```bash
podman rm -f kali-attacker && cyberlab shell
```

### Attacking THM / HTB from a VM (VM egress)
The range is air-gapped on purpose, so a spawned VM can reach other VMs and
nothing else. When a box needs to be hit from a guest instead of the attack
shell, open the one controlled hole:

```bash
cyberlab vpn route up                       # host tunnel + NAT + 2 FORWARD rules (asks for pkexec)
cyberlab spawn target-01                    # now the guest can reach the pushed subnets
cyberlab ssh target-01                      # from inside: ping / curl the target IP
cyberlab vpn route status                   # tunnel, pushed routes, rule count
cyberlab vpn route down                     # air-gap the range again
```

What it opens: `vibr-cyber` → tunnel, plus MASQUERADE so the platform gets a
source address it can answer. What it refuses: everything else leaving the
bridge (`-i vibr-cyber ! -o labvmtun -j DROP`, inserted above ufw's chains).
The host's own default route is untouched — THM/HTB only push their target
subnets.

DNS in the guest still comes from the host's dnsmasq on 10.10.10.1, so hostnames
resolve without any extra forwarding.

The helper lives in `etc/vm-route.sh` and is installed root-owned at
`/usr/local/libexec/cyberlab-vmroute` on first use (so a user-writable copy can
never be run as root).

### Web / bug bounty (HackerOne, PortSwigger) — no VPN needed
```bash
cyberlab shell                # then: burpsuite / zaproxy / ffuf / gobuster / nmap
```
Browser cookie isolation matters more than network isolation here — use a
dedicated Firefox profile for testing accounts.

### The attack box: Kali VM (main box)
One-time, ~4 GB download of the official Kali QEMU image:
```bash
cyberlab build-kali-vm            # -> /var/lib/libvirt/images/kali-base.qcow2 (0444)
```

Daily use — the VM is a copy-on-write overlay, so it survives reboots and only
`cyberlab destroy kali-attack` throws it away:
```bash
cyberlab attack                   # spawn if missing, start it, ssh in as kali/kali
```

With egress (THM/HTB targets from the VM):
```bash
cyberlab vpn route up             # range -> tunnel (asks for pkexec)
cyberlab attack                   # inside: nmap -sV <target IP>
cyberlab vpn route down
```

Why this replaces the container as the main box: the VM is a real kernel
boundary, so an exploit that crashes the guest, or a payload you pulled off a
target, cannot touch Arch. The container is still there for fast throwaway
web work (`cyberlab shell`), it shares your host kernel.

Tuning that makes it usable:
- `--cpu host-model` — the guest sees the real CPU (not `qemu64`), which is what
  hashcat and anything compiled inside the VM needs.
- virtio disk + virtio NIC, 4096 MB / 2 vCPU by default (`KALI_VM_RAM`,
  `KALI_VM_CPUS` at the top of `bin/cyberlab`).
- thin qcow2 overlay on a 0444 template: the base is never written to.
- the 4 GB base is only downloaded once; `build-kali-vm` resumes an interrupted
  download instead of starting over.
- the upstream image boots to a GDM login screen with **sshd off**. sshd is
  enabled in the golden base now, so a fresh `cyberlab spawn ... --base kali`
  answers on port 22 straight away.
- to promote anything else you set up inside `kali-attack` into the base, run
  `bash scripts/bake-kali-base.sh` (rootless: flattens the overlay with
  qemu-img and swaps it in — `virsh blockcommit` does not work offline here).

### Local vulnerable targets
```bash
cyberlab spawn target-01 2048     # air-gapped Debian VM, 2 GB RAM
cyberlab ls                       # find its IP
cyberlab ssh target-01            # creds: lab / lab
cyberlab destroy target-01        # wipe it completely
```

---

## 4. What `lab` never does

- It never opens or edits `debian12-base.qcow2` — always clone.
- It never adds a `<forward>`/NAT rule to `cyber-range`.
- It never touches your host routing table or `/etc/resolv.conf` for VPN work.
- It never asks for sudo — the one root step is `pkexec ./bootstrap.sh`, and `vpn route up` elevates through `pkexec`.

---

## 5. Layout

```
~/dotfiles-archsetup/cyber/
├── bin/cyberlab                 # the CLI
├── bootstrap.sh            # one-time root setup (idempotent, --dry-run)
├── etc/cyber-range.xml     # air-gapped libvirt network definition
├── etc/vm-route.sh         # installed root-owned as /usr/local/libexec/cyberlab-vmroute
├── etc/vpn-start.sh        # container-side tunnel bootstrap (DCO off, mssfix, killswitch)
├── etc/Containerfile       # attack container image
├── scripts/bake-kali-base.sh   # promote kali-attack changes into the golden base
├── etc/packages.txt        # tooling manifest (repo + aur:)
├── work/                   # shared with container at /work — engagement notes
├── logs/
└── vms/                    # (unused; overlays live in /var/lib/libvirt/images
                            #  because /home/phoenix is 0700 and qemu cannot read it)
```

`cyberlab doctor` runs 16 checks (libvirt URI, bridge/network, air-gap forward rules,
UFW default policy + DHCP/DNS rules, base image 0444 and disk-chain integrity,
mirror/VPN image cache, root-owned route helper, sshd reachability…). Green = 16/16;
anything less is real drift, not a false alarm.

---

## 6. Troubleshooting

| Symptom | Fix |
| --- | --- |
| Range shows inactive though the bridge exists | you are on `qemu:///session`; `export LIBVIRT_DEFAULT_URI=qemu:///system` |
| `net-start: Network is already in use by interface vibr-cyber` | stale bridge — `pkexec bootstrap.sh --skip-pkgs` |
| `cyberlab shell` has no tools | `cyberlab build-kali`, then `podman rm -f kali-attacker` |
| `cyberlab vpn up` hangs, log says `dco_new_peer: Operation not permitted` | DCO not disabled — see `etc/vpn-start.sh` |
| `cyberlab spawn` says image dir not writable | `pkexec bootstrap.sh --skip-pkgs` |
| VM cannot reach the THM/HTB target | the air gap is on — `cyberlab vpn route up`, then recreate the VM shell |
| `vpn route up` fails in FORWARD/NAT | helper not installed root-owned — run it once: `pkexec cyberlab vpn route up` (installs `/usr/local/libexec/cyberlab-vmroute`) |
| `cyberlab destroy` refuses with "base image" | by design — the golden `*base*.qcow2` is protected; destroy the overlay name instead |
| `cyberlab attack` spawns a fresh VM | auto-heal: if the overlay is missing or its disk chain is broken it rebuilds from the base and restarts sshd |
| `cyberlab build-kali-vm` download is slow or the mirror 404s | it fails over across mirrors with a speed floor and a SHA256 check; an interrupted run resumes instead of restarting |
| VM gets no DHCP lease | `virsh net-dhcp-leases cyber-range`; check the VM booted (`virsh console <name>`) |
| `cyberlab shell` has no internet with **no VPN** | `podman run --rm localhost/lab-kali ping -c1 1.1.1.1` to test pasta |
| `cyberlab shell` has no internet **with VPN** | expected — the killswitch removes the default route; only `10.48.0.0/12` is routed |
| VPN up but `tun0` missing | `podman logs labvpn` — usually wrong creds or expired THM config |
| VPN connects, but hostnames do not resolve inside the shell | DNS exception missing — `cyberlab vpn status` should say `resolvers pinned to the host gateway`; otherwise recreate the tunnel |
| Web pages hang / ssh freezes mid-session over the tunnel | MSS clamping — `cyberlab vpn status` must say `mssfix active on the openvpn process` |
| `LEAK RISK: IPv6 default route` | an RA re-added a `::/0`; `cyberlab vpn down && cyberlab vpn up` |
| Non-root packet capture fails | re-login after bootstrap (adds you to `wireshark` group) |
