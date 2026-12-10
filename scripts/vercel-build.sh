#!/usr/bin/env bash
set -euo pipefail

FLUTTER_CHANNEL="${FLUTTER_CHANNEL:-stable}"
API_BASE_URL="${API_BASE_URL:-https://ite152-backend.onrender.com}"
FLUTTER_DIR="$PWD/.flutter"

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  echo "Installing Flutter ($FLUTTER_CHANNEL)..."
  git clone --depth 1 --branch "$FLUTTER_CHANNEL" \
    https://github.com/flutter/flutter.git "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"

git config --global --add safe.directory "$FLUTTER_DIR" || true

flutter --version
flutter config --no-analytics >/dev/null 2>&1 || true
flutter pub get
flutter build web --release \
  --dart-define=API_BASE_URL="$API_BASE_URL" \
  --no-wasm-dry-run
