# Using the Cyber Lab Effectively

A practical operating guide. Commands that exist are exactly those in `cyberlab help`.

---

## 1. The mental model: three modes, pick one

| Mode | Command | Network | Use for |
| --- | --- | --- | --- |
| **Kali VM (main box)** | `cyberlab attack` | range + (optionally) tunnel | TryHackMe, HackTheBox, exploit dev — a real kernel boundary |
| **Web / bug bounty** | `cyberlab shell` | normal internet (pasta) | PortSwigger, HackerOne, anything HTTP |
| **VPN room (container)** | `cyberlab vpn up` → `cyberlab shell` | tunnel only, killswitch on | quick throwaway recon |
| **Local range** | `cyberlab spawn <name>` → `cyberlab ssh <name>` | air-gapped 10.10.10.0/24 | dedicated targets, AD labs |

The Kali VM is the default attack box. It lives on the range bridge, so it only
reaches THM/HTB when you open the egress hole (`cyberlab vpn route up`).

You never mix modes inside one shell. That is the whole point: the shell's network
is fixed at creation, so there is no way to "accidentally" be on the wrong network
mid-engagement.

---

## 2. The daily loop

```bash
cyberlab doctor                 # always first after a reboot
cyberlab up                     # range + attack box
cyberlab attack                 # ssh into the Kali VM (spawns it first time)
...
cyberlab vpn route down         # if you opened VM egress
cyberlab clean                  # end of session
```

`cyberlab doctor` is the one habit that saves you. If it is not 16/16, stop and fix
before attacking — the failure modes (session vs system libvirt, stale bridge,
killed DNS) all look like "the target is down".

---

## 3. TryHackMe / HackTheBox room workflow

```bash
cyberlab vpn up                        # wait for "KILLSWITCH ACTIVE"
cyberlab vpn status                    # trust but verify
cyberlab shell
```

From a **VM** instead of the attack shell (opt-in, asks for pkexec):

```bash
cyberlab vpn route up                  # open the one hole: range -> tunnel
cyberlab spawn target-01               # guest can now reach the target subnet
cyberlab ssh target-01
cyberlab vpn route down                # air-gap the range again when done
```

Inside the shell:

```bash
mkdir -p /work/thm-<room>         # /work IS your host's cyber/work dir
cd /work/thm-<room>

nmap -sV -T4 -p- <targetip> -oA nmap-all
nmap -sC -sV -p <open> <targetip> -oA nmap-detail
ffuf -w /usr/share/seclists/Discovery/Web-Content/raft-medium-directories.txt \
     -u http://<targetip>/FUZZ -mc 200,204,301,302,401,403 -o ffuf.json -of json
```

**Critical difference from a normal pentest box: while the tunnel is up there is no
default route.** That means:

- `apt install`, `pip install`, `git clone`, downloading wordlists → **all fail**
- `curl https://example.com` → `Network is unreachable`. This is correct behaviour.
- DNS still resolves (resolvers are pinned to the host gateway, the only thing that
  keeps a route). Hostnames of lab targets work; anything outside resolves but is
  still unroutable.

So: install tools **before** `cyberlab vpn up`:

```bash
cyberlab pkgs install <pkg>       # on the host, uses pasta, works regardless of VPN
```

When you finish: `cyberlab vpn down` (it removes the shell too, because podman cannot
delete a netns that is in use), then `cyberlab shell` again if you keep working.

---

## 4. PortSwigger / HackerOne workflow

```bash
cyberlab shell
```

No VPN, full internet. The important isolation here is **browser**, not network:

- Use a **separate Firefox profile** for testing accounts (`firefox -P pentest --no-remote`)
- Keep each HackerOne programme in its own `/work/<programme>/` folder
- Burp/ZAP run on the **host** and you point the container at them:

```bash
# inside the shell, proxy to a Burp instance on the host
export http_proxy=http://host.containers.internal:8080
export https_proxy=http://host.containers.internal:8080
ffuf -x http://host.containers.internal:8080 ...
```

Never load a target's JS into your daily-driver browser profile.

---

## 5. Local practice targets

```bash
cyberlab spawn victim 2048          # 2 GB RAM CoW clone
cyberlab ls                         # see its IP
cyberlab ssh victim                 # creds lab / lab
```

Use this when you want a **kernel boundary**: running a real exploit, a malicious
payload you pulled off a target, Windows/AD tooling, or anything you would not run
directly on Arch. The container is for tooling; the VM is for unfriendly binaries.

```bash
cyberlab destroy victim             # disk gone, zero residue
```

Two VMs on the range can talk to each other — that is how you build an AD lab
(DC + victim) without ever touching the internet.

---

## 6. Tool map by phase

| Phase | Tools in the image |
| --- | --- |
| Recon / ports | `nmap` |
| Web content discovery | `ffuf`, `gobuster`, `feroxbuster` |
| Web fingerprint | `whatweb`, `nikto` |
| Web exploitation | `sqlmap` |
| Credentials / cracking | `hydra`, `john`, `hashcat` |
| SMB / LDAP / AD | `nxc`, `smbclient`, `ldapsearch` |
| Windows post-ex | `impacket-secretsdump`, `impacket-wmiexec`, `impacket-samrdump`, `impacket-rpcdump`, `impacket-netview` |
| Traffic | `tcpdump`, `socat` |

Note: Kali's `impacket` package ships only those five scripts. If you need
`psexec`, `wmiexec` covers the same ground; for the full set:

```bash
cyberlab pkgs install python3-pip   # then inside a no-VPN shell: pip install impacket
```

Wordlists live at `/usr/share/seclists` and `/usr/share/wordlists`.

---

## 7. Engagement hygiene (this is what makes the lab "clean")

```bash
cyberlab work        # prints the path — this folder is /work inside the shell
```

Per engagement, one folder:

```
work/
  thm-<room>/
    notes.md          # findings as you go, with timestamps
    nmap-*            # scan output (-oA, never paste-only)
    loot/             # creds, hashes, tokens
    screenshots/
```

Rules that pay off later:

- `-oA`/`-o` on every scanner, always. You will need to re-read output you forgot.
- Write the **exact command** next to each result. "found /admin" is worthless in a
  report; `ffuf ... -w raft-medium ... -mc 200` is reproducible.
- Keep creds/keys out of `notes.md` history you might share.
- `cyberlab destroy` the VM when done — leftover overlays are how the 1.6 GB orphan
  appeared in the first place.

---

## 8. Time-saving habits

```bash
cyberlab shell nmap -sV 10.48.1.5     # one-shot, no interactive shell
cyberlab ls                           # IPs without hunting DHCP leases
cyberlab ip victim                    # just the IP
cyberlab vpn status                   # confirms killswitch before you trust it
```

Inside the shell, use `tmux` — a dropped SSH session should not kill a 20-minute
scan. Also set:

```bash
export ll="ls -lah"              # or whatever you like; the image has vim, less, jq
```

---

## 9. When something looks broken

| Symptom | Reality | Fix |
| --- | --- | --- |
| `Network is unreachable` with VPN up | correct — killswitch | nothing, by design |
| Hostnames fail to resolve with VPN up | DNS exception missing | `cyberlab vpn down; cyberlab vpn up` — status must print `resolvers pinned` |
| Pages hang / ssh freezes mid-session | MSS clamping (`mssfix` push rejected) | status must print `mssfix active on the openvpn process` |
| `apt`/`pip` fails with VPN up | no default route | `cyberlab pkgs install` on host |
| Shell has no tools | old/blank shell | `podman rm -f kali-attacker; cyberlab shell` |
| Shell can't reach tunnel | created before VPN | `cyberlab vpn down; cyberlab vpn up; cyberlab shell` |
| VM has no IP | slow boot | `cyberlab ip <name>`, or `virsh console <name>` |
| `cyberlab doctor` < 16 | state drift | `pkexec ./bootstrap.sh --skip-pkgs` |

---

## 10. What to never do

- Do not run the base image domain directly — it is deleted; always `cyberlab spawn`.
  A `*base*.qcow2` is `0444` and `cyberlab destroy` will refuse to delete it on purpose.
- Do not add a `<forward>` to `cyber-range`; that breaks the air-gap.
- Do not run untrusted binaries in the container thinking it is isolation — it
  shares your kernel. Use a VM.
- Do not attack anything outside the scope of a room/programme. The tunnel and the
  range are the only things this setup protects; scope is on you.
