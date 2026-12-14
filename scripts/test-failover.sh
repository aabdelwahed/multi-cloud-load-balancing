#!/usr/bin/env bash
# Stop the chosen backend manually before this test; restore it afterward.
set -Eeuo pipefail
[[ $# -ge 2 && $# -le 3 ]] || { echo "Usage: bash $0 URL aws|azure|gcp [REQUESTS]" >&2; exit 2; }
case "$2" in aws|azure|gcp) ;; *) echo 'Unknown provider' >&2; exit 2 ;; esac
base=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$base/check-responses.sh" "$1" "${3:-30}" "$2"
