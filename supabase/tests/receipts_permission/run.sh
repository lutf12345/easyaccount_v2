#!/bin/bash
# Checks that receipt uploads follow the `expenses` permission, against a
# throwaway local Postgres.
# Usage: PGHOST=/tmp PGPORT=5432 PGUSER=postgres ./run.sh
# Builds a fresh database "receipts_permission_test": the Supabase stand-in
# (shared with admin_access), every migration before 20261211, seed users and
# grants, before.sql (the old policy refuses a manager), the new migration,
# then check.sql (prints ALL CHECKS PASSED).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
MIG="$HERE/../../migrations"
NEW="$MIG/20261211000000_receipts_permission.sql"
DB=receipts_permission_test
P="psql -v ON_ERROR_STOP=1 -q"
$P -d postgres -c "drop database if exists $DB" -c "create database $DB"
$P -d $DB -f "$HERE/../admin_access/stub.sql"
for f in "$MIG"/*.sql; do
  [[ $f == "$NEW" ]] && continue
  $P -d $DB -1 -f "$f" >/dev/null
done
$P -d $DB -f "$HERE/seed.sql" >/dev/null
$P -d $DB -f "$HERE/helpers.sql" -f "$HERE/before.sql"
$P -d $DB -1 -f "$NEW"
$P -d $DB -f "$HERE/helpers.sql" -f "$HERE/check.sql"
