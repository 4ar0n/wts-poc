#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
API_BASE_URL="${API_BASE_URL:-http://lky.local:8012/api}"

echo "Building Flutter web with API_BASE_URL=${API_BASE_URL}"
cd "${ROOT}/frontend"
flutter pub get
flutter build web --release --dart-define=API_BASE_URL="${API_BASE_URL}"

echo "Building Docker images"
cd "${ROOT}"
docker compose build "$@"
