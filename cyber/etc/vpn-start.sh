#!/bin/sh
# ============================================================================
#  Tunnel bootstrap — runs INSIDE the labvpn container.
#  Called as: sh /vpn-start.sh <config-name.ovpn>
#
#  Why --disable-dco: openvpn >= 2.6 defaults to the ovpn-dco kernel offload.
#  A rootless container cannot program the kernel module, so the handshake dies
#  with "dco_new_peer: Operation not permitted". Userspace tun is required.
#
#  Why routes, not firewall rules, for the killswitch: once the tunnel is up we
#  delete the default route and keep ONLY a /32 host route to the VPN server so
#  openvpn can reconnect. With no default route there is nowhere for traffic to
#  leak to if the tunnel collapses. This survives even if iptables is absent.
#
#  DNS exception: deleting the default route also kills every resolver in
#  /etc/resolv.conf, so every tool that resolves a name hangs (nmap reverse
#  lookups, curl, msf, anything by hostname). Neither HTB nor THM pushes a DNS
#  server and their tunnels do not forward arbitrary internet, so DNS is kept
#  alive by pinning ONLY the resolver IPs to the original gateway. Target
#  traffic still has no default route to leak through.
#
#  IPv4 only was a hole: the RA-installed IPv6 default route kept escaping past
#  the killswitch. It is deleted too.
# ============================================================================
set -e

CONF="/vpn/$1"

if [ ! -f "$CONF" ]; then
	echo "config not found: $CONF"
	exit 1
fi

if ! command -v openvpn >/dev/null 2>&1; then
	apk add --no-cache openvpn >/dev/null 2>&1 || {
		echo "could not install openvpn"; exit 1
	}
fi

SERVER=$(awk '/^remote /{print $2; exit}' "$CONF")
DEF_GW=$(ip route show default 2>/dev/null | awk '/default/{print $3; exit}')
DEF_DEV=$(ip route show default 2>/dev/null | awk '/default/{print $5; exit}')
echo "preflight: server=${SERVER:-?} gw=${DEF_GW:-?} dev=${DEF_DEV:-?}"

# Start the tunnel in the background; watch the log for completion.
# --mssfix: THM pushes "mssfix 1320", but OpenVPN 2.7 rejects it at runtime
# ("Options error: option 'mssfix' cannot be used in this context
# [PUSH-OPTIONS]"), so MSS clamping is silently never applied and TCP stalls on
# large packets inside the tunnel — pages hang, ssh freezes mid-session. Setting
# it locally (where it IS allowed) is the fix. 1320 is what THM asks for and is
# safe for HTB's 1500-byte path too.
openvpn --config "$CONF" --dev tun --auth-nocache --disable-dco --mssfix 1320 >/tmp/vpn.log 2>&1 &

i=0
while [ $i -lt 90 ]; do
	grep -q 'Initialization Sequence Completed' /tmp/vpn.log && break
	sleep 2
	i=$((i + 1))
done

if ! grep -q 'Initialization Sequence Completed' /tmp/vpn.log; then
	echo 'TUNNEL FAILED'
	tail -20 /tmp/vpn.log
	exit 1
fi

# Killswitch: pin the VPN server's own transport, then remove the default route.
if [ -n "$SERVER" ] && [ -n "$DEF_GW" ] && [ -n "$DEF_DEV" ]; then
	ip route replace "$SERVER/32" via "$DEF_GW" dev "$DEF_DEV" 2>/dev/null || true
fi
ip route del default 2>/dev/null || true
# same for IPv6: a router advertisement can hand out a ::/0 that outlives the v4 one
ip -6 route del default 2>/dev/null || true

# Keep DNS alive: pin only the resolvers themselves to the old gateway.
if [ -n "$DEF_GW" ] && [ -n "$DEF_DEV" ]; then
	for dns in $(awk '/^nameserver/{print $2}' /etc/resolv.conf 2>/dev/null); do
		case "$dns" in
		*:*) ip -6 route replace "$dns/128" via "$DEF_GW" dev "$DEF_DEV" 2>/dev/null || true ;;
		*.*) ip route replace "$dns/32" via "$DEF_GW" dev "$DEF_DEV" 2>/dev/null || true ;;
		esac
	done
fi

if ip route show default 2>/dev/null | grep -q default; then
	echo 'WARNING: default route still present — killswitch NOT confirmed'
else
	echo 'KILLSWITCH ACTIVE (no default route outside the tunnel)'
fi

ip -4 route
wait
