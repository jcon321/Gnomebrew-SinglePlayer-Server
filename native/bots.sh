#!/bin/bash
# Turn on or off what Gnomebrew's bots need from the server (quests/lua_modules/gnomebrew-bots): the
# #bot... commands and spells going in the book by themselves, for every character. Gnomebrew's SINGLE
# PLAYER turns it on for its own server; this is for the native one. No restart needed.
#   native/bots.sh [on|off]        without either: which it is
set -euo pipefail
source "$(dirname "$0")/common.sh"

off="DELETE FROM data_buckets WHERE \`key\`='gnomebrew-bots';"
case "${1:-}" in
	on) db "$DB_NAME" -e "$off INSERT INTO data_buckets (\`key\`, value) VALUES ('gnomebrew-bots', '1');" ;;
	off) db "$DB_NAME" -e "$off" ;;
	"") ;;
	*) echo "usage: $0 [on|off]"; exit 1 ;;
esac
value="$(db -N "$DB_NAME" -e "SELECT value FROM data_buckets WHERE \`key\`='gnomebrew-bots'")"
[ "$value" = 1 ] && echo "bot commands are on" || echo "bot commands are off"
