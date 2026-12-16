#!/bin/bash
# Checks the admin-approval migration against a throwaway local Postgres.
# Usage: PGHOST=/tmp PGPORT=5432 PGUSER=postgres ./run.sh
# Builds a fresh database "admin_access_test": a stand-in for Supabase's auth
# and storage schemas, every migration before 20261210, seed users, the new
# migration, then check.sql (prints ALL CHECKS PASSED).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
MIG="$HERE/../../migrations"
DB=admin_access_test
P="psql -v ON_ERROR_STOP=1 -q"
$P -d postgres -c "drop database if exists $DB" -c "create database $DB"
$P -d $DB -f "$HERE/stub.sql"
for f in "$MIG"/*.sql; do
  [[ $f == *20261210000000_admin_access.sql ]] && continue
  $P -d $DB -1 -f "$f" >/dev/null
done
$P -d $DB -f "$HERE/seed.sql" >/dev/null
$P -d $DB -1 -f "$MIG/20261210000000_admin_access.sql"
$P -d $DB -f "$HERE/check.sql"
