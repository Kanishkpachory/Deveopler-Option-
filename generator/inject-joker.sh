#!/bin/bash
set -e

OUTPUT_DIR="${1:-$HOME/G03-pipeline/generated}"
CONFIG="$OUTPUT_DIR/configuration.json"
INSTALL="$OUTPUT_DIR/install_script.sh"

if [ ! -f "$CONFIG" ] || [ ! -f "$INSTALL" ]; then
    echo "ERROR :$CONFIG or $INSTALL missing.Run generate.sh first." >&2
    exit 1
fi

#Extract joker flag
JOKER_FLAG=$(grep -oE 's\|FLAG\|[^|]+\|' "$INSTALL" | head -1 | sed -E 's/s\|FLAG\|([^|]+)\|/\1/')

if [ -z "$JOKER_FLAG" ]; then
    echo "ERROR : joker flag not found in install_script.sh" >&2
    exit 1
fi

echo "[inject] Joker flag extracted (value redacted, ${#JOKER_FLAG} chars)"

# Inject into config via jq
TMP=$(mktemp)
jq --arg f "$JOKER_FLAG" '.joker.flag = $f' "$CONFIG" > "$TMP"
mv "$TMP" "$CONFIG"

# Verify
NEW_HASH=$(sha256sum "$CONFIG" | awk '{print $1}')
echo "[inject] .joker.flag set in $CONFIG"
echo "[inject] New config hash: $NEW_HASH"
