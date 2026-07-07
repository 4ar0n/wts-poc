#!/bin/sh
set -e

if [ -z "${GOOGLE_SERVICE_ACCOUNT_JSON:-}" ] && [ -z "${GOOGLE_SERVICE_ACCOUNT_JSON_B64:-}" ]; then
  echo "Set GOOGLE_SERVICE_ACCOUNT_JSON or GOOGLE_SERVICE_ACCOUNT_JSON_B64 in .env" >&2
  exit 1
fi

CREDENTIALS_FILE=/tmp/gcp-service-account.json

if [ -n "${GOOGLE_SERVICE_ACCOUNT_JSON_B64:-}" ]; then
  printf '%s' "$GOOGLE_SERVICE_ACCOUNT_JSON_B64" | base64 -d > "$CREDENTIALS_FILE"
else
  printf '%s' "$GOOGLE_SERVICE_ACCOUNT_JSON" > "$CREDENTIALS_FILE"
fi

export GOOGLE_APPLICATION_CREDENTIALS="$CREDENTIALS_FILE"

exec /cloud-sql-proxy "$@"
