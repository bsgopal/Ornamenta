#!/usr/bin/env bash
set -euo pipefail

if ! command -v flutter >/dev/null 2>&1; then
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 /tmp/flutter
  export PATH="/tmp/flutter/bin:$PATH"
fi

flutter --version
flutter config --enable-web
flutter pub get

if [ -n "${API_BASE_URL:-}" ]; then
  echo "Building Flutter Web with API_BASE_URL=${API_BASE_URL}"
  flutter build web --release --dart-define="API_BASE_URL=${API_BASE_URL}"
else
  echo "WARNING: API_BASE_URL is not set; building with default config."
  flutter build web --release
fi
