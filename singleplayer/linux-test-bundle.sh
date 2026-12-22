#!/bin/bash
# A Linux stand-in for the Windows bundle (singleplayer/package.ps1), for testing Gnomebrew's single
# player launcher on Linux (its tools/sp_check). Same layout, but the programs are symlinks: bin/ to
# the native build in server/build/bin, mariadb/bin/ to the system's MariaDB (apt mariadb-server),
# quests and Maps to the checkouts. Nothing is copied but the config and the unzipped dump.
#
#   singleplayer/linux-test-bundle.sh OUTDIR [VERSION]
set -euo pipefail
source "$(dirname "$0")/../native/common.sh"

out="${1:?usage: $0 OUTDIR [VERSION]}"
version="${2:-linux-test}"
[ -x "$BIN/world" ] || { echo "No build at $BIN; build first (see CLAUDE.md)"; exit 1; }
[ -d "$MAPS_DIR" ] || { echo "Maps checkout not found at $MAPS_DIR (set MAPS_DIR)"; exit 1; }

rm -rf "$out"
mkdir -p "$out/bin" "$out/mariadb/bin" "$out/config" "$out/sql/dump"
for b in "${SERVER_BINS[@]}"; do
	ln -s "$BIN/$b" "$out/bin/$b"
done
for tool in mariadbd mariadb mariadb-install-db mariadb-admin mariadb-upgrade mariadb-check; do
	path="$(command -v "$tool" || true)"
	[ -n "$path" ] || path="/usr/sbin/$tool"
	[ -x "$path" ] || { echo "MariaDB's $tool not found (apt install mariadb-server mariadb-client)"; exit 1; }
	ln -s "$path" "$out/mariadb/bin/$tool"
done
cp "$REPO"/singleplayer/config/*.json "$out/config/"
cp "$REPO"/server/loginserver/login_util/*.conf "$REPO"/server/utils/patches/*.conf "$out/config/"
ln -s "$REPO/quests" "$out/quests"
ln -s "$(realpath "$MAPS_DIR")" "$out/Maps"
ln -s "$REPO/sql/migrations" "$out/sql/migrations"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
unzip -q "$REPO/server/utils/sql/database_full/alkabor_latest.zip" -d "$work"
for prefix in alkabor_ data_tables_ login_tables_ player_tables_; do
	find "$work" -name "${prefix}*.sql" -exec cp {} "$out/sql/dump/" \;
done
cat > "$out/bundle.ini" <<EOF
[bundle]
format=1
version=$version
server_commit=$(git -C "$REPO" rev-parse HEAD)
maps_commit=$(git -C "$MAPS_DIR" rev-parse HEAD 2>/dev/null || true)
mariadb=$(mariadbd --version 2>/dev/null | awk '{print $3}')

[contents]
; folder=files bytes description (as package.ps1 writes them; symlinks followed)
EOF
contents() {
	local dir="$1" description="$2" files bytes
	files="$(find -L "$out/$dir" -type f | wc -l)"
	bytes="$(find -L "$out/$dir" -type f -printf '%s\n' | awk '{s+=$1} END {printf "%d", s}')"
	echo "$dir=$files $bytes $description" >> "$out/bundle.ini"
}
contents bin "the server programs (symlinks to the native build)"
contents mariadb "the system's MariaDB (symlinks)"
contents Maps "the zone maps (EQMacEmu/Maps)"
contents quests "the quest scripts"
contents sql "the world's database and the migrations"
contents config "the servers' config and opcode files"
echo "Linux test bundle at $out"
