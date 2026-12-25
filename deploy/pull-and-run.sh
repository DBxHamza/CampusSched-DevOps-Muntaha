#!/usr/bin/env bash
# Runs on the app server: pull the new images from ECR, then update Docker Compose and Minikube.
set -euo pipefail
cd "$(dirname "$0")/.."
docker run --rm --network host amazon/aws-cli ecr get-login-password --region ap-southeast-1 \
  | docker login -u AWS --password-stdin "$REGISTRY_HOST"
for image in app solver migrate; do
  docker pull -q "$REGISTRY_HOST/campussched/$image:latest"
  docker tag "$REGISTRY_HOST/campussched/$image:latest" "campussched/$image:latest"
done
docker compose up -d --no-build
bash k8s/deploy.sh
