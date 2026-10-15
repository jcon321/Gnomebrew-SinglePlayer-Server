#!/bin/bash
# Assemble the runtime dir (default: runtime/ at the repo root, gitignored).
# Mirrors the "Preparing environment" half of docker/eqmacemu/init.sh.
#
# Binaries, quests and Maps are symlinked, so rebuilds and quest edits are picked up
# without re-running this. Re-run after changing docker/config/* or the *.conf files:
# the config is always overwritten from docker/config.
set -euo pipefail
source "$(dirname "$0")/../common.sh"

[ -x "$BIN/world" ] || { echo "No build at $BIN; build first (see CLAUDE.md)"; exit 1; }
[ -d "$MAPS_DIR" ] || { echo "Maps checkout not found at $MAPS_DIR (set MAPS_DIR)"; exit 1; }

mkdir -p "$RUNTIME/logs/console" "$RUNTIME/shared"

echo "Symlinking binaries, Maps and quests"
for b in "${SERVER_BINS[@]}"; do
	ln -sfn "$BIN/$b" "$RUNTIME/$b"
done
ln -sfn "$(realpath "$MAPS_DIR")" "$RUNTIME/Maps"
ln -sfn "$REPO/quests" "$RUNTIME/quests"

echo "Copying static opcodes"
cp "$REPO"/server/loginserver/login_util/*.conf "$RUNTIME/"
cp "$REPO"/server/utils/patches/*.conf "$RUNTIME/"

echo "Copying config"
cp "$CONFIG/login.json" "$RUNTIME/"
sed 's#"exe": "[^"]*"#"exe": "'"$BIN"'/zone"#' "$CONFIG/eqemu_config.json" > "$RUNTIME/eqemu_config.json"

echo "Runtime ready at $RUNTIME"
