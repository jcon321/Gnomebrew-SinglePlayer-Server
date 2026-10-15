#!/bin/bash
# Start the server stack from the runtime dir. Mirrors docker/eqmacemu/entrypoint.sh.
# Console output goes to runtime/logs/console/<name>.log; the servers also write
# their own logs to runtime/logs/.
set -euo pipefail
source "$(dirname "$0")/common.sh"

[ -f "$RUNTIME/eqemu_config.json" ] || { echo "No runtime at $RUNTIME; run native/init/3-prep.sh first"; exit 1; }
systemctl is-active --quiet mariadb || { echo "mariadb is not running (sudo systemctl start mariadb)"; exit 1; }

if [ -n "$(server_pids "${SERVER_BINS[@]}")" ]; then
	echo "Server processes already running; use native/stop.sh first"
	exit 1
fi

cd "$RUNTIME"

echo "Loading shared memory..."
if ! ./shared_memory > logs/console/shared_memory.log 2>&1; then
	echo "shared_memory failed; see $RUNTIME/logs/console/shared_memory.log"
	exit 1
fi

launch() {
	local log="$1"; shift
	nohup "$@" > "logs/console/$log.log" 2>&1 &
	echo "  $log (pid $!)"
}

echo "Starting servers"
launch loginserver ./loginserver
launch world ./world
sleep 2 # let world come up before launchers connect
launch eqlaunch-dynzone1 ./eqlaunch dynzone1
launch eqlaunch-boats ./eqlaunch boats
launch queryserv ./queryserv
launch ucs ./ucs

echo "Server is starting. Check with native/status.sh"
