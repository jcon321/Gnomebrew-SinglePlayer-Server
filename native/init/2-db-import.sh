#!/bin/bash
# (Re)create the peq database from the full dump. Mirrors docker/eqmacemu/init.sh.
#
#   native/init/2-db-import.sh           # refuses if peq already has tables
#   native/init/2-db-import.sh --force   # DROPS peq first: destroys accounts and characters
#
# Needs the one-time root setup first: sudo mariadb < native/init/1-db-root-setup.sql
set -euo pipefail
source "$(dirname "$0")/../common.sh"

tables="$(db -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$DB_NAME'")"
if [ "$tables" -gt 0 ] && [ "${1:-}" != "--force" ]; then
	echo "Database '$DB_NAME' already has $tables tables. Re-run with --force to DROP it (destroys characters)."
	exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
unzip -q "$REPO/server/utils/sql/database_full/alkabor_latest.zip" -d "$work"
# Sometimes the zip has the sql files in a folder, sometimes not
dump="$(dirname "$(find "$work" -name 'alkabor_*.sql' | head -1)")"

echo "Drop and create database $DB_NAME"
db -e "DROP DATABASE IF EXISTS \`$DB_NAME\`; CREATE DATABASE \`$DB_NAME\`;"

for prefix in alkabor data_tables login_tables player_tables; do
	for f in "$dump"/${prefix}_*.sql; do
		echo "Sourcing $(basename "$f")..."
		db "$DB_NAME" < "$f"
	done
done

echo "Sourcing local development scripts"
for f in "$CONFIG"/db/local/*.sql; do
	echo "  $(basename "$f")"
	db "$DB_NAME" < "$f"
done

# Required updates that aren't in the main dump yet (same list as docker/eqmacemu/init.sh)
echo "Sourcing required updates missing from dump"
for f in 2025_05_26_Add_Detail_Player_Event_Logging.sql 2025_07_05_player_event_logs_table.sql; do
	echo "  $f"
	db "$DB_NAME" < "$REPO/server/utils/sql/git/required/$f"
done

echo "Database $DB_NAME imported: $(db -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$DB_NAME'") tables"
