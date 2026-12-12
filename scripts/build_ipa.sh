#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="KidsIOS"
OUT_DIR="$ROOT/dist"
APP_PATH="$ROOT/.theos/_/Applications/$APP_NAME.app"

if [[ ! -f "$APP_PATH/$APP_NAME" ]]; then
  echo "Missing application executable: $APP_PATH/$APP_NAME" >&2
  exit 1
fi

mkdir -p "$OUT_DIR/Payload"
rm -rf "$OUT_DIR/Payload/$APP_NAME.app"
cp -a "$APP_PATH" "$OUT_DIR/Payload/$APP_NAME.app"

if command -v ldid >/dev/null 2>&1; then
  ldid -S"$ROOT/entitlements.plist" "$OUT_DIR/Payload/$APP_NAME.app/$APP_NAME"
fi

chmod 644 "$OUT_DIR/Payload/$APP_NAME.app/Info.plist"
chmod 755 "$OUT_DIR/Payload/$APP_NAME.app/$APP_NAME"

(cd "$OUT_DIR" && rm -f "$APP_NAME.ipa" && zip -qry "$APP_NAME.ipa" Payload)
echo "Built $OUT_DIR/$APP_NAME.ipa"
file "$OUT_DIR/Payload/$APP_NAME.app/$APP_NAME"
