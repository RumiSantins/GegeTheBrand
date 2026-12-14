#!/bin/sh
set -eu

PORT="${PORT:-8000}"
DB_PATH="${DATABASE_PATH:-/app/data/database.db}"
DB_DIR="$(dirname "$DB_PATH")"

mkdir -p "$DB_DIR" /app/static/uploads

if [ -n "${GCS_DB_BUCKET:-}" ]; then
    cat > /tmp/litestream.yml <<EOF
dbs:
  - path: ${DB_PATH}
    replicas:
      - url: gcs://${GCS_DB_BUCKET}/litestream/database.db
        sync-interval: 1s
EOF

    echo "Restoring SQLite replica from gs://${GCS_DB_BUCKET}/litestream/database.db if present..."
    litestream restore -config /tmp/litestream.yml -if-db-not-exists -if-replica-exists "${DB_PATH}"

    if [ ! -f "${DB_PATH}" ] && [ -n "${GCS_SEED_OBJECT:-}" ]; then
        echo "Downloading seed database gs://${GCS_DB_BUCKET}/${GCS_SEED_OBJECT}..."
        DB_PATH_TARGET="${DB_PATH}" python -c "
import os
from google.cloud import storage
client = storage.Client()
bucket = client.bucket(os.environ['GCS_DB_BUCKET'])
blob = bucket.blob(os.environ['GCS_SEED_OBJECT'])
if blob.exists():
    blob.download_to_filename(os.environ['DB_PATH_TARGET'])
    print('Seed database downloaded.')
else:
    print('Seed object not found; starting with empty database.')
" || true
    fi

    exec litestream replicate -config /tmp/litestream.yml -exec "uvicorn main:app --host 0.0.0.0 --port ${PORT}"
else
    exec uvicorn main:app --host 0.0.0.0 --port "${PORT}"
fi
