#!/bin/bash
# Show running server processes and their listening ports.
source "$(dirname "$0")/common.sh"

pids="$(server_pids "${SERVER_BINS[@]}")"
if [ -z "$pids" ]; then
	echo "No server processes running."
	exit 0
fi
ps -o pid,etime,args -p $(echo $pids | tr ' ' ',')
echo
ss -lntupH 2>/dev/null | grep -E "pid=($(echo $pids | tr ' ' '|'))," | awk '{print $1, $5, $7}' | sort -k2
