#!/bin/bash

#create cms config and cms secret Secrets for one student namespace.
set -e
set -o pipefail
namespace="$1"
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
gen_dir="${2:-$project_dir/generated}"

if [ -z "$namespace" ]; then
    echo "Usage :$0 <namespace>[generated directory]"
    exit 1
fi

if [[ ! "$namespace" =~ ^cms-student-[0-9]+$ ]]; then
    echo "Use a namespace such as cms student=3"
    exit 1
fi

for file in configuration.json secrets/wp-db-password secrets/wp-admin-password; do
    if [ ! -s "$gen_dir/$file" ]; then
        echo "Missing: $gen_dir/$file"
        echo "Run generate.sh,inject-joker.sh and derive-secrets.sh"
        exit 1
    fi
done

if ! command -v k3s >/dev/null 2>&1; then
    echo "K3s is not install"
    exit 1
fi

if ! sudo k3s kubectl get namespace "$namespace" >/dev/null 2>&1; then
    echo "Creating namespace $namespace"
    sudo k3s kubectl create namespace "$namespace"
fi

# onfiguration.json alo has the WordPress password and the joker flag,
echo "Writing cms config"
sudo k3s kubectl create secret generic cms-config -n "$namespace" \
    --from-file=configuration.json="$gen_dir/configuration.json" \
    --dry-run=client -o yaml | sudo k3s kubectl apply --server-side --force-conflicts -f -

echo "Writing cms secrets"
sudo k3s kubectl create secret generic cms-secrets -n "$namespace" \
    --from-file=wp-db-password="$gen_dir/secrets/wp-db-password" \
    --from-file=wp-admin-password="$gen_dir/secrets/wp-admin-password" \
    --dry-run=client -o yaml | sudo k3s kubectl apply --server-side --force-conflicts -f -

#shows only name and how many kes each secret has
sudo k3s kubectl get secret cms-config cms-secrets -n "$namespace"
