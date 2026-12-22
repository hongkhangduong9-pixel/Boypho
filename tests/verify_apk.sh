#!/usr/bin/env bash
# Kiểm tra APK Android debug sau khi Godot export.
# Dùng: bash tests/verify_apk.sh [đường-dẫn-apk]   (mặc định: build/tap-vao-le-debug.apk)
# Cần: unzip, sha256sum, aapt2 và apksigner (tìm trong $ANDROID_SDK_ROOT/build-tools/*).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APK_REL="${1:-build/tap-vao-le-debug.apk}"
if [[ "$APK_REL" != /* ]]; then
  APK="$ROOT_DIR/$APK_REL"
else
  APK="$APK_REL"
fi

PKG="${ANDROID_PACKAGE:-com.antigem.tapvaole}"
MIN_SIZE_BYTES=$((10 * 1024 * 1024))
REQUIRED_ENTRIES=(
  "AndroidManifest.xml"
  "classes.dex"
  "resources.arsc"
  "lib/arm64-v8a/libgodot_android.so"
  "assets/assets.sparsepck"
)

CHECKS=0
FAILURES=0
pass() {
  CHECKS=$((CHECKS + 1))
  printf '  ok   %s\n' "$1"
}
fail() {
  CHECKS=$((CHECKS + 1))
  FAILURES=$((FAILURES + 1))
  printf '  FAIL %s\n' "$1" >&2
}

if [[ ! -f "$APK" ]]; then
  echo "FAIL: không tìm thấy APK: $APK" >&2
  exit 1
fi

echo "== verify_apk: $APK"

# 1. Kích thước + checksum
SIZE_BYTES="$(wc -c <"$APK" | tr -d ' ')"
SIZE_MB="$((SIZE_BYTES / 1024 / 1024))"
if ((SIZE_BYTES >= MIN_SIZE_BYTES)); then
  pass "APK có kích thước hợp lý (${SIZE_MB} MB)"
else
  fail "APK quá nhỏ (${SIZE_MB} MB, cần >= $((MIN_SIZE_BYTES / 1024 / 1024)) MB)"
fi

APK_DIR="$(dirname "$APK")"
APK_NAME="$(basename "$APK")"
(
  cd "$APK_DIR"
  sha256sum "$APK_NAME" >"$APK_NAME.sha256"
)
SHA256="$(cut -d' ' -f1 "$APK_DIR/$APK_NAME.sha256")"
pass "sha256 = $SHA256 (đã ghi $APK_NAME.sha256)"

# 2. Cấu trúc APK
if ENTRIES="$(unzip -Z1 "$APK" 2>/dev/null)"; then
  for entry in "${REQUIRED_ENTRIES[@]}"; do
    if grep -Fxq "$entry" <<<"$ENTRIES"; then
      pass "có $entry"
    else
      fail "thiếu $entry trong APK"
    fi
  done
else
  fail "unzip không đọc được APK (file hỏng hoặc không phải zip)"
fi

# 3. Tìm aapt2 + apksigner trong Android SDK build-tools mới nhất
AAPT2="${AAPT2:-}"
APKSIGNER="${APKSIGNER:-}"
if [[ -z "$AAPT2" || -z "$APKSIGNER" ]]; then
  SDK_DIR="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
  if [[ -z "$SDK_DIR" && -d "$HOME/Android/Sdk" ]]; then
    SDK_DIR="$HOME/Android/Sdk"
  fi
  BUILD_TOOLS_DIR=""
  if [[ -n "$SDK_DIR" && -d "$SDK_DIR/build-tools" ]]; then
    BUILD_TOOLS_DIR="$(find "$SDK_DIR/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
  fi
  if [[ -z "$AAPT2" && -n "$BUILD_TOOLS_DIR" && -x "$BUILD_TOOLS_DIR/aapt2" ]]; then
    AAPT2="$BUILD_TOOLS_DIR/aapt2"
  fi
  if [[ -z "$APKSIGNER" && -n "$BUILD_TOOLS_DIR" && -x "$BUILD_TOOLS_DIR/apksigner" ]]; then
    APKSIGNER="$BUILD_TOOLS_DIR/apksigner"
  fi
fi
[[ -z "$AAPT2" ]] && AAPT2="$(command -v aapt2 || true)"
[[ -z "$APKSIGNER" ]] && APKSIGNER="$(command -v apksigner || true)"

# 4. Manifest qua aapt2: package, debuggable, activity khởi chạy
if [[ -n "$AAPT2" && -x "$AAPT2" ]]; then
  if BADGING="$("$AAPT2" dump badging "$APK" 2>&1)"; then
    if grep -Fq "package: name='$PKG'" <<<"$BADGING"; then
      pass "package = $PKG"
    else
      fail "package không phải $PKG"
    fi
    if grep -Eq '^application-debuggable$' <<<"$BADGING"; then
      pass "APK là bản debug (application-debuggable)"
    else
      fail "APK không có application-debuggable"
    fi
    if grep -Eq '^launchable-activity:' <<<"$BADGING"; then
      pass "có activity khởi chạy (launchable-activity)"
    else
      fail "thiếu launchable-activity"
    fi
  else
    fail "aapt2 dump badging lỗi"
    printf '%s\n' "$BADGING" >&2
  fi
else
  fail "không tìm thấy aapt2 (đặt ANDROID_SDK_ROOT hoặc AAPT2=...)"
fi

# 5. Chữ ký
if [[ -n "$APKSIGNER" && -x "$APKSIGNER" ]]; then
  if SIG_OUT="$("$APKSIGNER" verify --verbose --print-certs "$APK" 2>&1)"; then
    if grep -Eq '^Verifies$' <<<"$SIG_OUT"; then
      pass "chữ ký APK hợp lệ (apksigner verify)"
    else
      fail "apksigner không xác nhận chữ ký"
    fi
    if grep -Eq 'Signer #1 certificate DN:.*CN=Android Debug' <<<"$SIG_OUT"; then
      pass "ký bằng debug keystore (CN=Android Debug)"
    else
      fail "không ký bằng debug keystore"
    fi
  else
    fail "apksigner verify thất bại"
    printf '%s\n' "$SIG_OUT" >&2
  fi
else
  fail "không tìm thấy apksigner (đặt ANDROID_SDK_ROOT hoặc APKSIGNER=...)"
fi

echo
if ((FAILURES > 0)); then
  echo "APK VERIFY FAILED: $FAILURES/$CHECKS kiểm tra lỗi" >&2
  exit 1
fi
echo "APK VERIFY PASSED ($CHECKS kiểm tra)"
