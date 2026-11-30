#!/bin/bash
# Apply any new sql/migrations to the native peq database (see sql/migrate.sh). Safe to run any
# time, and again after pulling: the ones already applied are skipped.
set -euo pipefail
source "$(dirname "$0")/common.sh"
"$REPO/sql/migrate.sh" -h"$DB_HOST" -P"$DB_PORT" -u"$DB_USER" -p"$DB_PASS" "$DB_NAME"
