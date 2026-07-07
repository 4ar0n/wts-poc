#!/usr/bin/env bash
set -euo pipefail

HOSTNAME="${DEV_HOST:-lky.local}"
HOSTS_FILE="/etc/hosts"
ENTRY="127.0.0.1 ${HOSTNAME}"

if grep -Eq "[[:space:]]${HOSTNAME}([[:space:]]|$)" "$HOSTS_FILE"; then
  echo "${HOSTNAME} is already in ${HOSTS_FILE}"
  exit 0
fi

echo "Adding ${ENTRY} to ${HOSTS_FILE}"
if printf '%s\n' "$ENTRY" | sudo tee -a "$HOSTS_FILE" >/dev/null; then
  echo "Done. Open http://${HOSTNAME}:8011"
else
  echo "Could not update ${HOSTS_FILE} automatically."
  echo "Run this in your terminal:"
  echo "  sudo sh -c 'echo \"${ENTRY}\" >> ${HOSTS_FILE}'"
  exit 1
fi
