#!/usr/bin/env bash
# 构建 XHSLiquid.dylib（iphoneos arm64）
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"
python3 tools/gen_patterns_header.py

mkdir -p build dist
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
OUT="$ROOT/dist/XHSLiquid.dylib"

xcrun --sdk iphoneos clang \
  -arch arm64 \
  -miphoneos-version-min=15.0 \
  -isysroot "$SDK" \
  -dynamiclib -fobjc-arc -O2 -fno-omit-frame-pointer \
  -install_name "@executable_path/Frameworks/XHSLiquid.dylib" \
  -I "$ROOT/Sources" \
  -framework Foundation -framework UIKit -framework QuartzCore -lz \
  "$ROOT/Sources/XHSLiquid.m" \
  "$ROOT/Sources/XHSConfigCore.m" \
  "$ROOT/Sources/XHSBypassPanel.m" \
  -o "$OUT"

SIGN_IDENTITY=${CODESIGN_IDENTITY:--}
codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$OUT" >/dev/null
echo "built: $OUT"
codesign --verify --verbose=1 "$OUT" 2>&1 | tail -2
