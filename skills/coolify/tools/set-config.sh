#!/usr/bin/env bash
set -euo pipefail

KEY="${1:?Usage: $0 <key> <value>}"
VALUE="${2:?Usage: $0 <key> <value>}"

ENV_FILE="deploy/.env.deploy"

# The file is sourced, so an unquoted | (Coolify tokens are <id>|<hash>) would run as a pipe.
LINE="${KEY}=\"$(printf '%s' "$VALUE" | sed 's/[\\"$`]/\\&/g')\""

if grep -q "^${KEY}=" "$ENV_FILE" 2>/dev/null; then
  REPLACEMENT=$(printf '%s' "$LINE" | sed 's/[\\&|]/\\&/g')
  # BSD sed (macOS) requires a suffix after -i; GNU sed accepts one.
  sed -i.bak "s|^${KEY}=.*|${REPLACEMENT}|" "$ENV_FILE" && rm -f "${ENV_FILE}.bak"
else
  echo "$LINE" >> "$ENV_FILE"
fi

echo "Set ${KEY}"
