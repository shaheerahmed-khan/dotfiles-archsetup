#!/usr/bin/env bash
# ============================================================================
#  vm-route — let the air-gapped VM range reach HTB/THM target subnets.
#
#  Root helper. Called by `cyberlab vpn route {up|down|status}`, which re-execs
#  itself through pkexec; you should never need to run this by hand.
#
#  Why it exists: the `cyber-range` bridge has no <forward>/NAT on purpose, so
#  guests can only reach each other. That is right for local targets and useless
#  for THM/HTB. This opens exactly ONE path — VM -> host -> tun -> platform —
#  and leaves the host's own routing alone.
#
#  What it does NOT do: touch the host default route. THM and HTB only push
#  their own target subnets (THM 10.48.0.0/12, HTB 10.129.0.0/16 + a few /24s),
#  and OpenVPN installs exactly those. Nothing else on the host changes route.
# ============================================================================
set -euo pipefail

BRIDGE="vibr-cyber"
SUBNET="10.10.10.0/24"
TUN="labvmtun"
PIDFILE="/run/cyberlab-vmroute.pid"
LOG="/var/log/cyberlab-vmroute.log"

die() { echo "$*" >&2; exit 1; }
is_up() { [[ -f "$PIDFILE" ]] && kill -0 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null; }

do_up() {
  local cfg="${1:-}"
  [[ -n "$cfg" && -f "$cfg" ]] || die "usage: $0 up /abs/path/to/config.ovpn"
  if is_up; then
    echo "vm-route already up (pid $(cat "$PIDFILE")) — 'cyberlab vpn route down' first"
    return 0
  fi

  rm -f "$LOG"
  # Same two lessons as the container tunnel:
  #   --disable-dco : rootless/headless startup cannot program the ovpn-dco
  #                   module -> "dco_new_peer: Operation not permitted".
  #   --mssfix 1320 : THM pushes mssfix 1320 and OpenVPN 2.7 refuses pushed
  #                   mssfix, so TCP stalls on large packets inside the tunnel.
  openvpn --config "$cfg" --dev "$TUN" --auth-nocache --disable-dco --mssfix 1320 \
          --daemon cyberlab-vmroute --writepid "$PIDFILE" --log "$LOG" --verb 3

  local i=0
  until grep -q 'Initialization Sequence Completed' "$LOG" 2>/dev/null || (( i++ >= 30 )); do
    sleep 1
  done
  if ! grep -q 'Initialization Sequence Completed' "$LOG" 2>/dev/null; then
    echo "TUNNEL FAILED — last lines of $LOG:" >&2
    tail -20 "$LOG" >&2 || true
    rm -f "$PIDFILE"
    exit 1
  fi

  # 1. NAT the range out of the tunnel. Without this the platform rejects the
  #    packets: they still carry the 10.10.10.x source the server has no route
  #    back to.
  iptables -t nat -C POSTROUTING -s "$SUBNET" -o "$TUN" -j MASQUERADE 2>/dev/null \
    || iptables -t nat -A POSTROUTING -s "$SUBNET" -o "$TUN" -j MASQUERADE

  # 2. Allow range -> tunnel, and only that. The DROP is inserted second so it
  #    sits below the ACCEPT; both are at the top of FORWARD, above ufw's chains.
  iptables -C FORWARD -i "$BRIDGE" -o "$TUN" -j ACCEPT 2>/dev/null \
    || iptables -I FORWARD 1 -i "$BRIDGE" -o "$TUN" -j ACCEPT
  iptables -C FORWARD -i "$BRIDGE" ! -o "$TUN" -j DROP 2>/dev/null \
    || iptables -I FORWARD 2 -i "$BRIDGE" ! -o "$TUN" -j DROP

  echo "vm-route up on $TUN"
  echo "reachable from the range (routes pushed by the platform):"
  ip -4 route show dev "$TUN" | sed 's/^/  /'
}

do_down() {
  if is_up; then kill "$(cat "$PIDFILE")" 2>/dev/null || true; sleep 1; fi
  rm -f "$PIDFILE"
  while iptables -C FORWARD -i "$BRIDGE" -o "$TUN" -j ACCEPT 2>/dev/null; do
    iptables -D FORWARD -i "$BRIDGE" -o "$TUN" -j ACCEPT; done
  while iptables -C FORWARD -i "$BRIDGE" ! -o "$TUN" -j DROP 2>/dev/null; do
    iptables -D FORWARD -i "$BRIDGE" ! -o "$TUN" -j DROP; done
  while iptables -t nat -C POSTROUTING -s "$SUBNET" -o "$TUN" -j MASQUERADE 2>/dev/null; do
    iptables -t nat -D POSTROUTING -s "$SUBNET" -o "$TUN" -j MASQUERADE; done
  echo "vm-route down (range is air-gapped again)"
}

do_status() {
  if is_up; then
    echo "tunnel  : running (pid $(cat "$PIDFILE")) on $TUN"
    ip -4 -o addr show dev "$TUN" 2>/dev/null | sed 's/^/          /' || true
    echo "routes  :"; ip -4 route show dev "$TUN" 2>/dev/null | sed 's/^/          /' || true
  else
    echo "tunnel  : not running"
  fi
  local n=0
  iptables -t nat -C POSTROUTING -s "$SUBNET" -o "$TUN" -j MASQUERADE 2>/dev/null && n=$((n+1))
  iptables -C FORWARD -i "$BRIDGE" -o "$TUN" -j ACCEPT 2>/dev/null && n=$((n+1))
  iptables -C FORWARD -i "$BRIDGE" ! -o "$TUN" -j DROP 2>/dev/null && n=$((n+1))
  echo "nftables: $n/3 range rules in place (nat-masquerade, forward-allow, forward-drop)"
  if is_up && [[ $n -eq 3 ]]; then echo "state   : VMs can reach the tunnel, nothing else"; fi
}

case "${1:-status}" in
  up)     shift || true; do_up "${1:-}" ;;
  down)   do_down ;;
  status) do_status ;;
  *)      die "usage: $0 {up <config.ovpn> | down | status}" ;;
esac
