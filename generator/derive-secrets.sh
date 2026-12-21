#!/bin/bash
set -e
PIPELINE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-$PIPELINE_DIR/generated}"
CONFIG="$OUT_DIR/configuration.json"
SECRETS_DIR="$OUT_DIR/secrets"

if [ ! -f "$CONFIG" ]; then
  echo "[secrets]ERROR : $CONFIG missing run generate.sh +inject-joker.sh first"
  exit 1
fi

mkdir -p "$SECRETS_DIR"
chmod 700 "$SECRETS_DIR"

jq -r '.wp.db.password' "$CONFIG" > "$SECRETS_DIR/wp-db-password"
jq -r '.wp.password'    "$CONFIG" > "$SECRETS_DIR/wp-admin-password"

chmod 600 "$SECRETS_DIR"/wp-*-password

echo "[secrets]. Written to $SECRETS_DIR/"
echo "wp-db-password : $(wc -c < "$SECRETS_DIR/wp-db-password")bytes"
echo "wp-admin-password:$(wc -c < "$SECRETS_DIR/wp-admin-password") bytes"
