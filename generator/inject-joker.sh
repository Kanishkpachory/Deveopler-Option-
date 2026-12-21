#!/bin/bash
set -e
set -o pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
out_dir="${1:-$project_dir/generated}"
config="$out_dir/configuration.json"
install="$out_dir/install_script.sh"
if [ ! -f "$config" ] || [ ! -f "$install" ]; then
    echo "ERROR :$config / $install missing. Run generate.sh first">&2
    exit 1
fi
joker_flag=$(grep -oE 's\|FLAG\|[^|]+\|' "$install" | head -1 | sed -E 's/s\|FLAG\|([^|]+)\|/\1/' || true)
if [ -z "$joker_flag" ]; then
    echo "ERROR :Joker flag not found in install_script.sh">&2
    exit 1
fi
echo "[inject] Joker flag found (value hidden,${#joker_flag} chars)"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
jq --arg f "$joker_flag" '.joker.flag = $f' "$config" > "$tmp"
mv "$tmp" "$config"
new_hash=$(sha256sum "$config" | awk '{print $1}')
echo "[inject] joker.flag set in $config"
echo "[inject] new config hash: $new_hash"
