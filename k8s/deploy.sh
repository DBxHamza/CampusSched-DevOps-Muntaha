#!/usr/bin/env bash
# Deploys the already-built images to Minikube. Run from the project folder on the app server.
set -euo pipefail
cd "$(dirname "$0")/.."
get() { grep "^$1=" .env | head -1 | cut -d= -f2-; }

minikube status >/dev/null 2>&1 || minikube start --driver=docker --cpus=2 --memory=3500 --ports=30080:30080
for image in app solver migrate; do minikube image load "campussched/$image:latest" --overwrite; done

kubectl create secret generic app-secret \
  --from-literal=POSTGRES_PASSWORD="$(get POSTGRES_PASSWORD)" \
  --from-literal=DATABASE_URL="postgresql://campussched:$(get POSTGRES_PASSWORD)@db:5432/campussched" \
  --from-literal=AI_SERVICE_KEY="$(get AI_SERVICE_KEY)" \
  --from-literal=FIELD_ENCRYPTION_KEY="$(get FIELD_ENCRYPTION_KEY)" \
  --from-literal=NEXT_PUBLIC_SUPABASE_URL="$(get NEXT_PUBLIC_SUPABASE_URL)" \
  --from-literal=NEXT_PUBLIC_SUPABASE_ANON_KEY="$(get NEXT_PUBLIC_SUPABASE_ANON_KEY)" \
  --from-literal=NEXT_PUBLIC_APP_URL="$(get NEXT_PUBLIC_APP_URL)" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl create configmap proxy-conf --from-file=default.conf=proxy/nginx.conf --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -f k8s/app.yaml
kubectl rollout status deployment/db --timeout=180s
kubectl delete job migrate --ignore-not-found
kubectl apply -f k8s/migrate.yaml
kubectl wait --for=condition=complete job/migrate --timeout=240s
kubectl rollout restart deployment/web deployment/api deployment/solver
for d in solver web api proxy; do kubectl rollout status "deployment/$d" --timeout=240s; done
