#!/bin/bash
set -e
set -o pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
vm_dir="${SUASECLAB_VM_DIR:-$HOME/suaseclab/virtual-machines}"
prof_py="$vm_dir/scripts/programs/suasploitable/data_center/python"
wordlist_dir="$vm_dir/files"
out_dir="${1:-$project_dir/generated}"
if [ -n "$SEED" ]; then
    seed="$SEED"
elif [ -f "$project_dir/REFERENCE_SEED" ]; then
    seed=$(tr -d '[:space:]' < "$project_dir/REFERENCE_SEED")
else
    echo "ERROR :set SEED or add REFERENCE_SEED at $project_dir">&2
    exit 1
fi

if [ ! -f "$prof_py/cms.py" ]; then
    echo "ERROR :cms not found at $prof_py" >&2
    exit 1
fi
for w in 500-worst-passwords.txt ssh-betterdefaultpasslist.txt; do
    if [ ! -f "$wordlist_dir/$w" ]; then
        echo "ERROR:wordlist $wordlist_dir/$w missing" >&2
        exit 1
    fi
done
SSH_PASSWORD="${SSH_PASSWORD:?Set SSH_PASSWORD env var}"
echo "[gen] SEED loaded"
cp -f "$wordlist_dir/500-worst-passwords.txt" /tmp/
cp -f "$wordlist_dir/ssh-betterdefaultpasslist.txt" /tmp/
rm -f /tmp/configuration.json /tmp/flags.txt /tmp/install_script.sh
mkdir -p "$out_dir"
out_dir="$(cd "$out_dir" && pwd)"
cd "$prof_py"
PYTHONHASHSEED=0 SSH_PASSWORD="$SSH_PASSWORD" python3 -c "
import random
random.seed(int('$seed'))
exec(open('cms.py').read())
"
for f in configuration.json flags.txt install_script.sh; do
    [ -f "/tmp/$f" ] || { echo "ERROR: /tmp/$f not created" >&2; exit 1; }
done
mkdir -p "$out_dir"
cp /tmp/configuration.json "$out_dir/"
cp /tmp/flags.txt "$out_dir/"
cp /tmp/install_script.sh "$out_dir/"
hash=$(sha256sum "$out_dir/configuration.json" | awk '{print $1}')
echo "[gen] Done"
echo " SHA256:$hash"
