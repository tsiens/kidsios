#!/usr/bin/env bash
set -euo pipefail

repo="${1:?Usage: remote-build-probe.sh /path/to/kidsios}"
cd "$repo"

echo "Host: $(hostname)"
echo "Docker: $(docker --version)"
echo "Compose: $(docker compose version)"
echo "Source: $(pwd)"

docker compose config
docker compose build
docker compose run --rm builder bash -lc "umask 022 && chmod -R a+rX /project/control && make ipa"
