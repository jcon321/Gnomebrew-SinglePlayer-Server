# Shared settings for native/*.sh (sourced, not executed)

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO/server/build/bin"
RUNTIME="${RUNTIME:-$REPO/runtime}"
MAPS_DIR="${MAPS_DIR:-$REPO/../Maps}"
CONFIG="$REPO/docker/config"

# Must match docker/config/eqemu_config.json
DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=peq
DB_USER=peq
DB_PASS=peqpass

SERVER_BINS=(world zone loginserver queryserv ucs shared_memory eqlaunch)

db() {
	mariadb -h"$DB_HOST" -P"$DB_PORT" -u"$DB_USER" -p"$DB_PASS" "$@"
}

# PIDs of our server processes: matched by executable path, so other users' or
# other checkouts' "zone"/"world" processes are never touched
server_pids() {
	local name pid exe
	for name in "$@"; do
		for pid in $(pgrep -u "$(id -u)" -x "$name"); do
			exe="$(readlink "/proc/$pid/exe" 2>/dev/null)" || continue
			[ "$exe" = "$BIN/$name" ] && echo "$pid"
		done
	done
}
