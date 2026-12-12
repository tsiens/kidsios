#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT/.env"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Missing $ENV_FILE" >&2
  exit 1
fi

read_env() {
  local key="$1"
  sed -n "s/^${key}=//p" "$ENV_FILE" | head -n1
}

HOST="$(read_env BUILD_HOST)"
USER="$(read_env BUILD_USER)"
PASSWORD="$(read_env BUILD_PASSWORD)"
REPO="$(read_env BUILD_REPO)"
PORT="$(read_env BUILD_SSH_PORT)"
SSH_KEY="$(read_env BUILD_SSH_KEY)"

if [[ -z "$HOST" || -z "$USER" || -z "$REPO" ]]; then
  echo "BUILD_HOST, BUILD_USER and BUILD_REPO are required in .env" >&2
  exit 1
fi

if [[ -z "$PASSWORD" && -z "$SSH_KEY" ]]; then
  echo "Configure BUILD_SSH_KEY or provide BUILD_PASSWORD in the ignored .env file" >&2
  exit 1
fi

SSH_OPTS=(-o StrictHostKeyChecking=accept-new -p "${PORT:-22}")
if [[ -n "$SSH_KEY" ]]; then
  SSH_OPTS+=(-i "$SSH_KEY")
fi

TAR_FILE="$(mktemp)"
trap 'rm -f "$TAR_FILE"' EXIT

tar \
  --exclude='.git' \
  --exclude='.env' \
  --exclude='.env.*' \
  --exclude='.ssh' \
  --exclude='*.p12' --exclude='*.pfx' --exclude='*.pem' --exclude='*.key' --exclude='*.mobileprovision' \
  --exclude='.theos' \
  --exclude='packages' \
  --exclude='dist' \
  --exclude='work' \
  --exclude='cache' --exclude='artifacts' --exclude='$out' \
  -czf "$TAR_FILE" \
  -C "$ROOT" .

if [[ -n "$SSH_KEY" ]]; then
  ssh "${SSH_OPTS[@]}" "$USER@$HOST" \
    "mkdir -p '$REPO' && tar -xzf - -C '$REPO' && chmod -R a+rX '$REPO/control' && cd '$REPO' && docker compose up --build --abort-on-container-exit --exit-code-from builder"
elif command -v sshpass >/dev/null 2>&1; then
  sshpass -p "$PASSWORD" ssh "${SSH_OPTS[@]}" "$USER@$HOST" \
    "mkdir -p '$REPO' && tar -xzf - -C '$REPO' && chmod -R a+rX '$REPO/control' && cd '$REPO' && docker compose up --build --abort-on-container-exit --exit-code-from builder"
else
  cat <<'EOF'
Password authentication was requested, but sshpass is unavailable in WSL.
Set BUILD_SSH_KEY to a private key path and configure that key on the remote host.
The .env password remains local and is not embedded in the repository or scripts.
EOF
  exit 1
fi

echo "Remote build completed. Check $REPO/dist/KidsIOS.ipa on the build host."
