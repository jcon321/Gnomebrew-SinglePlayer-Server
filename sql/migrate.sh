#!/bin/bash
# Apply the sql/migrations/*.sql files the database hasn't had yet, in file name order, and record
# each one in the gnomebrew_migrations table. Our own list: upstream's utils/sql/git/required isn't
# used. A migration has to be safe to run again (ADD COLUMN IF NOT EXISTS, CREATE TABLE IF NOT
# EXISTS, INSERT IGNORE...): one that fails part way is run again from the top next time.
#
# The arguments go to the mariadb client: the connection, then the database.
#   sql/migrate.sh -h127.0.0.1 -P3306 -upeq -ppeqpass peq     (native/migrate.sh does this)
#   sql/migrate.sh --database=peq                              (docker/eqmacemu/init.sh)
# Gnomebrew's single player launcher does the same thing from C++ with the bundle's copy of this folder.
set -euo pipefail
dir="$(cd "$(dirname "$0")" && pwd)/migrations"

mariadb -e "CREATE TABLE IF NOT EXISTS gnomebrew_migrations (
	name VARCHAR(255) NOT NULL PRIMARY KEY,
	applied_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP)" "$@"
applied="$(mariadb -N -e "SELECT name FROM gnomebrew_migrations" "$@")"

count=0
for f in "$dir"/*.sql; do
	name="$(basename "$f")"
	if grep -qxF "$name" <<<"$applied"; then
		continue
	fi
	echo "  $name"
	mariadb "$@" < "$f"
	mariadb -e "INSERT INTO gnomebrew_migrations (name) VALUES ('$name')" "$@"
	count=$((count + 1))
done
echo "Migrations: $count applied"
