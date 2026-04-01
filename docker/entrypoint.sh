#!/bin/sh
set -eu

OVPN_CONFIG="${OVPN_CONFIG:-/vpn/client.ovpn}"
OPENVPN_LOG="${OPENVPN_LOG:-/var/log/openvpn.log}"
DANTED_CONFIG_TEMPLATE="${DANTED_CONFIG_TEMPLATE:-/etc/danted.conf.template}"
DANTED_CONFIG="${DANTED_CONFIG:-/etc/danted.conf}"
TINYPROXY_CONFIG_TEMPLATE="${TINYPROXY_CONFIG_TEMPLATE:-/etc/tinyproxy/tinyproxy.conf.template}"
TINYPROXY_CONFIG="${TINYPROXY_CONFIG:-/etc/tinyproxy/tinyproxy.conf}"
HTTP_PROXY_PORT="${HTTP_PROXY_PORT:-8888}"
SOCKS_PROXY_PORT="${SOCKS_PROXY_PORT:-1080}"

if [ ! -c /dev/net/tun ]; then
  echo "Missing /dev/net/tun. Run the container with --device /dev/net/tun." >&2
  exit 1
fi

if [ ! -f "$OVPN_CONFIG" ]; then
  echo "OpenVPN config not found at $OVPN_CONFIG" >&2
  exit 1
fi

mkdir -p /var/log /run/openvpn
rm -f /tmp/tinyproxy.pid /tmp/tinyproxy.log /tmp/danted.log "$OPENVPN_LOG"

openvpn \
  --config "$OVPN_CONFIG" \
  --log "$OPENVPN_LOG" \
  --writepid /run/openvpn/openvpn.pid \
  --suppress-timestamps &
OPENVPN_PID=$!

cleanup() {
  if [ -n "${TINYPROXY_PID:-}" ] && kill -0 "$TINYPROXY_PID" 2>/dev/null; then
    kill "$TINYPROXY_PID" 2>/dev/null || true
    wait "$TINYPROXY_PID" 2>/dev/null || true
  fi

  if pgrep -x danted >/dev/null 2>&1; then
    pkill -TERM -x danted 2>/dev/null || true
  fi

  if kill -0 "$OPENVPN_PID" 2>/dev/null; then
    kill "$OPENVPN_PID" 2>/dev/null || true
    wait "$OPENVPN_PID" 2>/dev/null || true
  fi
}

trap cleanup INT TERM EXIT

for _ in $(seq 1 60); do
  if ! kill -0 "$OPENVPN_PID" 2>/dev/null; then
    echo "OpenVPN exited before tunnel initialization:" >&2
    cat "$OPENVPN_LOG" >&2 || true
    exit 1
  fi

  if grep -q "Initialization Sequence Completed" "$OPENVPN_LOG" 2>/dev/null; then
    break
  fi

  sleep 1
done

if ! grep -q "Initialization Sequence Completed" "$OPENVPN_LOG" 2>/dev/null; then
  echo "OpenVPN did not finish initialization within 60 seconds:" >&2
  cat "$OPENVPN_LOG" >&2 || true
  exit 1
fi

VPN_IFACE="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i <= NF; i++) if ($i == "dev") {print $(i + 1); exit}}')"

case "$VPN_IFACE" in
  tun*)
    ;;
  *)
    echo "Expected VPN traffic to route via tun*, got '${VPN_IFACE:-<empty>}'" >&2
    ip route >&2 || true
    exit 1
    ;;
esac

sed -e "s/__EXTERNAL_IFACE__/$VPN_IFACE/g" -e "s/__SOCKS_PROXY_PORT__/$SOCKS_PROXY_PORT/g" "$DANTED_CONFIG_TEMPLATE" > "$DANTED_CONFIG"
sed "s/__HTTP_PROXY_PORT__/$HTTP_PROXY_PORT/g" "$TINYPROXY_CONFIG_TEMPLATE" > "$TINYPROXY_CONFIG"

tinyproxy -d -c "$TINYPROXY_CONFIG" &
TINYPROXY_PID=$!

danted -f "$DANTED_CONFIG" &

sleep 1

if ! kill -0 "$TINYPROXY_PID" 2>/dev/null; then
  echo "tinyproxy failed to start" >&2
  cat /tmp/tinyproxy.log >&2 || true
  exit 1
fi

if ! pgrep -x danted >/dev/null 2>&1; then
  echo "danted failed to start" >&2
  cat /tmp/danted.log >&2 || true
  exit 1
fi

while :; do
  if ! kill -0 "$OPENVPN_PID" 2>/dev/null; then
    wait "$OPENVPN_PID"
    exit $?
  fi

  if ! kill -0 "$TINYPROXY_PID" 2>/dev/null; then
    echo "tinyproxy exited unexpectedly" >&2
    cat /tmp/tinyproxy.log >&2 || true
    exit 1
  fi

  if ! pgrep -x danted >/dev/null 2>&1; then
    echo "danted exited unexpectedly" >&2
    cat /tmp/danted.log >&2 || true
    exit 1
  fi

  sleep 2
done
