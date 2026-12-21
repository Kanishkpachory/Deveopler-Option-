#!/bin/bash
set -e
PIPELINE_DIR="$(cd "$(dirname "$0")" && pwd)"
IMAGE="${G03_IMAGE:-suaseclab-cms:g03}"
CONTAINER="${G03_CONTAINER:-g03-cms}"

echo "G03 CMS build & deploy"
echo "Image: $IMAGE"
echo "Container :$CONTAINER"

rm -rf "$PIPELINE_DIR/generated"
"$PIPELINE_DIR/generator/generate.sh"
"$PIPELINE_DIR/generator/inject-joker.sh"
"$PIPELINE_DIR/generator/derive-secrets.sh" >/dev/null

FINAL_HASH=$(sha256sum "$PIPELINE_DIR/generated/configuration.json" | awk '{print $1}')
echo "Final hash:$FINAL_HASH"

docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "ERROR :image $IMAGE not found"; exit 1; }
docker rm -f "$CONTAINER" 2>/dev/null || true

docker run -d \
  --name "$CONTAINER" \
  -p 127.0.0.1:8022:22 \
  -p 127.0.0.1:8080:80 \
  -p 127.0.0.1:8443:443 \
  -p 127.0.0.1:8025:25 \
  -p 127.0.0.1:8143:143 \
  -p 127.0.0.1:8587:587 \
  -p 127.0.0.1:8993:993 \
  -v "$PIPELINE_DIR/generated/configuration.json:/run/config/configuration.json:ro" \
  -v "$PIPELINE_DIR/generated/secrets:/run/secrets:ro" \
  "$IMAGE"

sleep 2
docker ps --filter "name=$CONTAINER" --format "  {{.Names}}  {{.Status}}"
echo "DONE hash:$FINAL_HASH"
