#!/usr/bin/env bash
# UI tests (Playwright, Selenium, Pylenium) against BASE_URL; fails if any test fails.
set -euo pipefail
cd "$(dirname "$0")"
BASE_URL=${BASE_URL:-http://localhost}
docker build -q -t campussched/tests .
docker rm -f selenium >/dev/null 2>&1 || true
docker run -d --name selenium --network host --shm-size=1g selenium/standalone-chrome:latest >/dev/null
trap 'docker rm -f selenium >/dev/null' EXIT
for _ in $(seq 1 60); do curl -fs http://localhost:4444/status | grep -q '"ready": *true' && break; sleep 2; done
mkdir -p results
docker run --rm --network host -v "$PWD/results:/results" \
  -e BASE_URL="$BASE_URL" -e TEST_EMAIL -e TEST_PASSWORD campussched/tests
