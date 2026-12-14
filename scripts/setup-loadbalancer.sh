#!/usr/bin/env bash
# Run only on a dedicated Ubuntu 22.04 lab load balancer.
set -Eeuo pipefail
if [[ $# -ne 3 ]]; then
    echo "Usage: sudo bash $0 AWS_IP AZURE_IP GCP_IP" >&2; exit 2
fi
[[ $EUID -eq 0 ]] || { echo 'Run with sudo' >&2; exit 1; }
. /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 22.04 ]] || {
    echo 'This lab targets Ubuntu 22.04 LTS.' >&2; exit 1;
}
command -v python3 >/dev/null || {
    echo 'Install python3 before running this script.' >&2; exit 1;
}
# Strictly validate inputs before installing packages or writing config.
python3 - "$@" <<'PY'
import ipaddress, sys
reserved = [ipaddress.ip_network(n) for n in
            ('192.0.2.0/24', '198.51.100.0/24', '203.0.113.0/24')]
try:
    ips = [ipaddress.IPv4Address(v) for v in sys.argv[1:]]
    if len(set(ips)) != 3:
        raise ValueError('Three distinct backend addresses are required')
    for ip in ips:
        if (ip.is_loopback or ip.is_unspecified or ip.is_multicast or
            ip.is_link_local or ip.is_reserved or any(ip in n for n in reserved)):
            raise ValueError('Use actual reachable backend addresses, not placeholders')
except ValueError as exc:
    sys.exit(str(exc))
PY
base=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
template="$base/nginx/multicloud.conf.template"
[[ -r $template ]] || { echo 'Missing NGINX template' >&2; exit 1; }
apt-get update
apt-get install -y nginx curl
conf=/etc/nginx/conf.d/multicloud.conf
default=/etc/nginx/sites-enabled/default
# Do not overwrite an existing lab configuration or custom default site.
[[ ! -e $conf && ! -L $conf ]] || { echo "$conf already exists; review manually." >&2; exit 1; }
if [[ -e $default || -L $default ]]; then
    [[ -L $default && $(readlink -f "$default") == /etc/nginx/sites-available/default ]] || {
        echo 'Custom default site detected; stop and review.' >&2; exit 1;
    }
fi
tmp=$(mktemp)
removed=0
installed=0
success=0
cleanup() {
    rm -f -- "$tmp"
    if [[ $success == 0 ]]; then
        if [[ $installed == 1 ]]; then rm -f -- "$conf"; fi
        if [[ $removed == 1 ]]; then ln -s /etc/nginx/sites-available/default "$default"; fi
        nginx -t && systemctl reload nginx || true
    fi
}
trap cleanup EXIT
sed -e "s/__AWS_IP__/$1/g" -e "s/__AZURE_IP__/$2/g" -e "s/__GCP_IP__/$3/g" "$template" > "$tmp"
install -m 0644 "$tmp" "$conf"
installed=1
if [[ -L $default ]]; then
    unlink "$default"
    removed=1
fi
nginx -t
systemctl enable --now nginx
systemctl reload nginx
success=1
echo 'Load balancer configured. Run the verification scripts from an authorized client.'
