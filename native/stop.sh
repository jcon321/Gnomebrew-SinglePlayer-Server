#!/bin/bash
# Stop all server processes started from this checkout's build.
# Launchers go first so they don't respawn zones.
set -uo pipefail
source "$(dirname "$0")/common.sh"

stop_group() {
	local pids
	pids="$(server_pids "$@")"
	[ -z "$pids" ] && return
	echo "Stopping $*: $(echo $pids)"
	kill $pids 2>/dev/null
	for _ in $(seq 20); do
		[ -z "$(server_pids "$@")" ] && return
		sleep 0.5
	done
	pids="$(server_pids "$@")"
	[ -n "$pids" ] && { echo "Force killing: $(echo $pids)"; kill -9 $pids 2>/dev/null; }
}

stop_group eqlaunch
stop_group zone
stop_group world loginserver queryserv ucs shared_memory
echo "Stopped."
