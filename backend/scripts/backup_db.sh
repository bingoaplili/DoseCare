#!/usr/bin/env bash
# Backs up the DoseCare PostgreSQL database BEFORE any migration or import.
# Run from the backend folder:   bash scripts/backup_db.sh
# Output: backups/dosecare_YYYYMMDD_HHMMSS.dump  (restore with pg_restore, see PHASE2_README.md)
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || { echo "ERROR: backend/.env not found."; exit 1; }
command -v pg_dump >/dev/null || { echo "ERROR: pg_dump not found. Install PostgreSQL client tools (e.g. 'brew install libpq' then add it to PATH)."; exit 1; }

URL=$(grep -E '^DATABASE_URL=' .env | head -1 | cut -d= -f2- | tr -d '"' | tr -d "'")
[ -n "$URL" ] || { echo "ERROR: DATABASE_URL is empty in .env"; exit 1; }
URL=${URL/postgresql+psycopg2:/postgresql:}   # libpq does not understand the SQLAlchemy driver suffix

mkdir -p backups
OUT="backups/dosecare_$(date +%Y%m%d_%H%M%S).dump"
pg_dump --format=custom --no-owner --file "$OUT" "$URL"
pg_restore --list "$OUT" >/dev/null           # proves the backup file is readable
echo "Backup created and verified: $OUT ($(du -h "$OUT" | cut -f1))"
