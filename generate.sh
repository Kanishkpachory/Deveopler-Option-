#!/bin/bash
set -e

PIPELINE_DIR="$(cd "$(dirname "$0")" && pwd)"
PROF_PY="$HOME/suaseclab/virtual-machines/scripts/programs/suasploitable/data_center/python"
WORDLIST_DIR="$HOME/suaseclab/virtual-machines/files"
OUTPUT_DIR="$PIPELINE_DIR/generated"

if [ ! -f "$PIPELINE_DIR/REFERENCE_SEED" ]; then
    echo "ERROR: REFERENCE_SEED missing at $PIPELINE_DIR" >&2
    exit 1
fi
if [ ! -f "$PROF_PY/cms.py" ]; then
    echo "ERROR: Prof's cms.py not found at $PROF_PY" >&2
    exit 1
fi
for w in 500-worst-passwords.txt ssh-betterdefaultpasslist.txt; do
    if [ ! -f "$WORDLIST_DIR/$w" ]; then
        echo "ERROR: wordlist $WORDLIST_DIR/$w missing" >&2
        exit 1
    fi
done

SEED=$(tr -d '[:space:]' < "$PIPELINE_DIR/REFERENCE_SEED")
SSH_PASSWORD="${SSH_PASSWORD:?Set SSH_PASSWORD env var (see prof's suasploitable-cms.pkr.hcl for the VM-faithful value)}"

echo "[gen] SEED=$SEED"

cp -f "$WORDLIST_DIR/500-worst-passwords.txt"       /tmp/
cp -f "$WORDLIST_DIR/ssh-betterdefaultpasslist.txt" /tmp/
rm -f /tmp/configuration.json /tmp/flags.txt /tmp/install_script.sh

cd "$PROF_PY"
PYTHONHASHSEED=0 SSH_PASSWORD="$SSH_PASSWORD" python3 -c "
import random
random.seed(int('$SEED'))
exec(open('cms.py').read())
"

for f in configuration.json flags.txt install_script.sh; do
    [ -f "/tmp/$f" ] || { echo "ERROR: /tmp/$f not created" >&2; exit 1; }
done

mkdir -p "$OUTPUT_DIR"
cp /tmp/configuration.json "$OUTPUT_DIR/"
cp /tmp/flags.txt          "$OUTPUT_DIR/"
cp /tmp/install_script.sh  "$OUTPUT_DIR/"

HASH=$(sha256sum "$OUTPUT_DIR/configuration.json" | awk '{print $1}')
echo "[gen] DONE"
echo "  SHA256: $HASH"
