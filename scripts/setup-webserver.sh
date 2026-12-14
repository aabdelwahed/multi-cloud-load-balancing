#!/usr/bin/env bash
# Run only on a dedicated, disposable Ubuntu lab backend.
set -Eeuo pipefail
if [[ $# -ne 1 ]]; then
    echo "Usage: sudo bash $0 aws|azure|gcp" >&2; exit 2
fi
case "$1" in
    aws)   name=AWS ;;
    azure) name=Azure ;;
    gcp)   name=GCP ;;
    *) echo 'Unknown provider' >&2; exit 2 ;;
esac
[[ $EUID -eq 0 ]] || { echo 'Run with sudo' >&2; exit 1; }
. /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 22.04 ]] || {
    echo 'This lab targets Ubuntu 22.04 LTS.' >&2; exit 1;
}
apt-get update
apt-get install -y nginx curl
# Refuse to overwrite a different custom index page.
page=/var/www/html/index.html
expected="<h1>$name Web Server</h1>"
if [[ -e $page ]] && [[ $(cat "$page") != "$expected" ]]; then
    echo "Existing $page differs. Review it manually before continuing." >&2
    exit 1
fi
printf '%s\n' "$expected" > "$page"
nginx -t
systemctl enable --now nginx
systemctl reload nginx
curl --fail --silent --show-error --max-time 10 http://127.0.0.1/
echo "Backend configured: $name"
