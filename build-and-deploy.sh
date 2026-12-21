#!/bin/bash
set -e
set -o pipefail
project_dir="$(cd "$(dirname "$0")" && pwd)"
image="${G03_IMAGE:-suaseclab-cms:g03}"
container="${G03_CONTAINER:-g03-cms}"
mode="docker"
namespace=""

while [ $# -gt 0 ]; do
    case "$1" in
        --k8s)
            mode="k8s"
            namespace="$2"
            shift
            if [ $# -gt 0 ]; then shift; fi
            ;;
        *)
            echo "ERROR :unknown arg $1" >&2
            echo "usage:build-and-deploy.sh[--k8s <namespace>]" >&2
            exit 1
            ;;
    esac
done

if [ "$mode" = "k8s" ]; then
    if ! echo "$namespace" | grep -qE '^cms-student-[0-9]+$'; then
        echo "ERROR :namespace must look like cms-student-<N>,got'$namespace'" >&2
        exit 1
    fi
    command -v k3s >/dev/null 2>&1 || { echo "ERROR :k3s not found" >&2; exit 1; }
    #importing the img onl;y if k3 does not have it.
    if ! sudo k3s ctr -n k8s.io images ls -q | grep -xF "docker.io/library/$image" >/dev/null; then
        docker image inspect "$image" >/dev/null 2>&1 || { echo "ERROR: image $image not found in K3s or Docker" >&2; exit 1; }
        echo "Importing $image into K3s"
        docker save "$image" | sudo k3s ctr -n k8s.io images import -
    fi
fi

echo "G03 CMS build and deploy"
echo "mode:$mode"
echo "image : $image"
rm -rf "$project_dir/generated"
"$project_dir/generator/generate.sh"
"$project_dir/generator/inject-joker.sh"
"$project_dir/generator/derive-secrets.sh" >/dev/null
final_hash=$(sha256sum "$project_dir/generated/configuration.json" | awk '{print $1}')
echo "Config hash : $final_hash"

if [ "$mode" = "docker" ]; then
    docker image inspect "$image" >/dev/null 2>&1 || { echo "ERROR: image $image not found" >&2; exit 1; }
    docker rm -f "$container" 2>/dev/null || true
    docker run -d \
      --name "$container"\
      -p 127.0.0.1:8022:22 \
      -p 127.0.0.1:8080:80\
      -p 127.0.0.1:8443:443 \
      -p 127.0.0.1:8025:25\
      -p 127.0.0.1:8143:143\
      -p 127.0.0.1:8587:587\
      -p 127.0.0.1:8993:993 \
      -v "$project_dir/generated/configuration.json:/run/config/configuration.json:ro" \
      -v "$project_dir/generated/secrets:/run/secrets:ro" \
      "$image"
    sleep 2
    docker ps --filter "name=$container" --format "  {{.Names}}  {{.Status}}"
    echo "DONE hash :$final_hash"
    exit 0
fi
#step 2 : k8s mode
"$project_dir/generator/provision-k3s.sh" "$namespace" "$project_dir/generated"
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/hardening/network-policy.yaml"
sudo k3s kubectl apply -n "$namespace" -f "$project_dir/k3s/storage.yaml" -f "$project_dir/k3s/deployment.yaml" -f "$project_dir/k3s/service.yaml"
echo "Done"
echo "namespace :$namespace"
echo "config hash : $final_hash"
sudo k3s kubectl get pods -n "$namespace" -l app=cms
