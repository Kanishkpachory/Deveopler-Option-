#!/bin/bash

set -e

namespace="$1"
runtime="$2"
backup_dir="$3"

if [ "$#" -ne 3 ]; then
    echo "Usage: $0 <namespace> <runtime> <backup directory>"
    exit 1
fi

if [[ ! "$namespace" =~ ^student-[0-9]+$ ]]; then
    echo "Use a namespace such as student-03"
    exit 1
fi

project_dir="$(cd "$(dirname "$0")/.." && pwd)"

if [ "$runtime" = "standard" ]; then
    deployment="deployment.yaml"
elif [ "$runtime" = "kata" ]; then
    deployment="deployment-kata.yaml"
    sudo k3s kubectl get runtimeclass kata
else
    echo "Runtime must be standard or kata"
    exit 1
fi

if [ ! -d "$backup_dir" ]; then
    echo "Backup directory not found"
    exit 1
fi

for archive in mariadb wordpress mail tls; do
    gzip -t "$backup_dir/$archive-volume.tar.gz"
done

if sudo k3s kubectl get namespace "$namespace" >/dev/null 2>&1; then
    echo "Namespace already exists"
    exit 1
fi

echo "Creating namespace..."
sudo k3s kubectl create namespace "$namespace"

echo "Setting up network policy and storage..."
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/hardening/network-policy.yaml"
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/k3s/storage.yaml"

echo "Restoring CMS data..."
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/k3s/restore-pod.yaml"

bash "$project_dir/scripts/restore-volumes.sh" "$backup_dir" "$namespace"

sudo k3s kubectl delete pod cms-restore -n "$namespace"

echo "Deploying CMS..."
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/k3s/$deployment"
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/k3s/service.yaml"

sudo k3s kubectl rollout status deployment/cms -n "$namespace" --timeout=180s

echo "CMS setup completed"
sudo k3s kubectl get pods,svc,pvc -n "$namespace"
