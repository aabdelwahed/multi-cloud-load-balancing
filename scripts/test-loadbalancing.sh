#!/usr/bin/env bash
set -Eeuo pipefail
[[ $# -ge 1 && $# -le 2 ]] || { echo "Usage: bash $0 URL [REQUESTS]" >&2; exit 2; }
base=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$base/check-responses.sh" "$1" "${2:-30}" none
