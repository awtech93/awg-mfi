#!/bin/sh
set -eu
BACKUP_DIR="$(dirname "$0")"
STAMP="$(date +%Y%m%d_%H%M%S)"
FILE="$BACKUP_DIR/awg_mfi_${STAMP}.sql.gz"
docker exec awg-mfi-postgres pg_dump -U "${POSTGRES_USER:-awg_mfi}" "${POSTGRES_DB:-awg_mfi}" | gzip > "$FILE"
echo "Backup written to $FILE"
