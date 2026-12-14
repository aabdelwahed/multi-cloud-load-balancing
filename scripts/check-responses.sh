#!/usr/bin/env bash
# Shared verification helper. Does not modify any server.
set -Eeuo pipefail
if [[ $# -ne 3 ]]; then
    echo "Usage: bash $0 URL REQUESTS none|aws|azure|gcp" >&2; exit 2
fi
url=$1
requests=$2
excluded=$3
[[ $url == http://* || $url == https://* ]] || { echo 'Provide an HTTP(S) URL' >&2; exit 2; }
[[ $requests =~ ^[1-9][0-9]{0,2}$ ]] && (( requests >= 3 && requests <= 300 )) || {
    echo 'Request count must be 3-300' >&2; exit 2;
}
case "$excluded" in none|aws|azure|gcp) ;; *) exit 2 ;; esac
command -v curl >/dev/null || { echo 'Install curl' >&2; exit 1; }
declare -A count=([aws]=0 [azure]=0 [gcp]=0)
failed=0
for ((i=1; i<=requests; i++)); do
    if response=$(curl --fail --silent --show-error --connect-timeout 5 --max-time 20 -- "$url"); then
        case "$response" in
            '<h1>AWS Web Server</h1>') provider=aws ;;
            '<h1>Azure Web Server</h1>') provider=azure ;;
            '<h1>GCP Web Server</h1>') provider=gcp ;;
            *) echo "$i: Unexpected response"; failed=$((failed+1)); continue ;;
        esac
        count[$provider]=$((count[$provider]+1))
        printf '%s: %s\n' "$i" "$provider"
    else
        echo "$i: HTTP request failed"
        failed=$((failed+1))
    fi
done
printf 'AWS=%s Azure=%s GCP=%s Failed=%s\n' "${count[aws]}" "${count[azure]}" "${count[gcp]}" "$failed"
result=0
(( failed == 0 )) || result=1
for provider in aws azure gcp; do
    if [[ $provider == "$excluded" ]]; then
        (( count[$provider] == 0 )) || result=1
    else
        (( count[$provider] > 0 )) || result=1
    fi
done
if (( result == 0 )); then echo 'PASS'; else echo 'FAIL'; fi
exit "$result"
