#!/usr/bin/env bash
# Encrypted, streamed offsite PostgreSQL backups. Restic and Docker are required.
# No plaintext database dump is stored on the VPS.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT/infrastructure/vps/.env"
BACKUP_FILE="$ROOT/infrastructure/vps/backup.env"
COMPOSE_FILE="$ROOT/infrastructure/vps/compose.yaml"

if [[ ! -f "$ENV_FILE" || ! -f "$BACKUP_FILE" ]]; then
  echo "Missing private .env or backup.env; see docs/41-portable-vps-hosting.md" >&2
  exit 1
fi
for cmd in docker restic; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "$cmd is required for encrypted backup" >&2
    exit 1
  fi
done
if [[ "$(stat -c '%a' "$BACKUP_FILE")" != "600" ]]; then
  echo "backup.env must be chmod 600 before use" >&2
  exit 1
fi

# Private operator-created file; contains restic repository and credentials.
set -a
# shellcheck disable=SC1090
source "$BACKUP_FILE"
set +a
: "${RESTIC_REPOSITORY:?Configure RESTIC_REPOSITORY}"
: "${RESTIC_PASSWORD_FILE:?Configure RESTIC_PASSWORD_FILE}"
if [[ ! -f "$RESTIC_PASSWORD_FILE" ]]; then
  echo "Restic password file missing" >&2
  exit 1
fi

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
# The secret never enters the command line; pg_dump reads DB service variables.
docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" exec -T postgres \
  sh -c 'exec pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom' |
    restic backup --stdin --stdin-filename "anima-staging-${STAMP}.dump"
echo "Encrypted backup completed at ${STAMP}; test recovery on a separate database."
