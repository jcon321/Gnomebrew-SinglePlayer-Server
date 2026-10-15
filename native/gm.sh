#!/bin/bash
# Make a game account a GM (status 255). Log out and back in afterwards.
#   native/gm.sh <account name>
set -euo pipefail
source "$(dirname "$0")/common.sh"

[ $# -eq 1 ] || { echo "usage: $0 <account name>"; exit 1; }
rows="$(db -N "$DB_NAME" -e "UPDATE account SET status=255 WHERE name='${1//\'/}'; SELECT ROW_COUNT();")"
[ "$rows" -gt 0 ] && echo "$1 is now GM (status 255)" || echo "No change: account '$1' not found or already GM (it's created on first login)"
