#!/bin/bash

set -e

namespace="$1"
backup_dir="$2"

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <namespace> <backup directory>"
    exit 1
fi

if [[ ! "$namespace" =~ ^student-[0-9]+$ ]]; then
    echo "Invalid student namespace"
    exit 1
fi

project_dir="$(cd "$(dirname "$0")/.." && pwd)"

if [ ! -d "$backup_dir" ]; then
    echo "Backup directory not found"
    exit 1
fi

for archive in mariadb wordpress mail tls; do
    gzip -t "$backup_dir/$archive-volume.tar.gz"
done

sudo k3s kubectl get deployment cms -n "$namespace"
sudo k3s kubectl get pvc cms-db cms-wp cms-mail cms-tls -n "$namespace"

restore_pod=$(sudo k3s kubectl get pod cms-restore \
    -n "$namespace" --ignore-not-found -o name)

if [ -n "$restore_pod" ]; then
    echo "Restore pod already exists"
    exit 1
fi

echo "Stopping CMS..."
sudo k3s kubectl scale deployment cms -n "$namespace" --replicas=0

sudo k3s kubectl wait --for=delete pod \
    -l app=cms -n "$namespace" --timeout=180s

echo "Removing old storage..."
sudo k3s kubectl delete pvc cms-db cms-wp cms-mail cms-tls \
    -n "$namespace" --timeout=180s

echo "Creating storage..."
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/k3s/storage.yaml"

echo "Restoring backups..."
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/k3s/restore-pod.yaml"

bash "$project_dir/scripts/restore-volumes.sh" "$backup_dir" "$namespace"

sudo k3s kubectl delete pod cms-restore -n "$namespace"

echo "Starting CMS..."
sudo k3s kubectl scale deployment cms -n "$namespace" --replicas=1

sudo k3s kubectl rollout status deployment/cms \
    -n "$namespace" --timeout=180s

echo "CMS reset completed"
