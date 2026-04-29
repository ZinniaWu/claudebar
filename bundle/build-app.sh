#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/ClaudeBar.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$ROOT/bundle/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/swift/.build/release/ClaudeBar" "$APP/Contents/MacOS/ClaudeBar"
cp "$ROOT/hook/cb-hook" "$APP/Contents/Resources/cb-hook"

codesign --force --deep --sign - "$APP"
echo "Built: $APP"
