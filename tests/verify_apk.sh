#!/usr/bin/env bash
# Kiểm tra APK Android debug sau khi Godot export.
# Dùng: bash tests/verify_apk.sh [đường-dẫn-apk]   (mặc định: build/tap-vao-le-debug.apk)
# Cần: unzip, sha256sum, awk, aapt2 và apksigner (tìm trong $ANDROID_SDK_ROOT/build-tools/*).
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

# Debug keystore hợp lệ:
# - keystore chuẩn Android/CI tạo bằng keytool: "CN=Android Debug, O=Android, C=US"
# - keystore debug Godot tự tạo (AndroidSDKManager::create_editor_debug_keystore_if_needed):
#   "CN=Godot, OU=Godot Engine, O=Stichting Godot, C=NL"
is_debug_dn() {
  local dn="$1"
  [[ "$dn" == *"CN=Android Debug"* ]] && return 0
  [[ "$dn" == *"CN=Godot"* && "$dn" == *"OU=Godot Engine"* ]] && return 0
  return 1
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

# 4. Manifest qua aapt2: package + debuggable (badging), activity khởi chạy (xmltree)
BADGING=""
XMLTREE=""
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
  else
    fail "aapt2 dump badging lỗi"
  fi

  # Godot 4.8 dùng activity-alias (exported=true + targetActivity) làm điểm khởi chạy nên
  # aapt2 badging không in "launchable-activity". Kiểm tra trực tiếp trong AndroidManifest.xml.
  if XMLTREE="$("$AAPT2" dump xmltree --file AndroidManifest.xml "$APK" 2>&1)"; then
    LAUNCHER="$(awk '
      function leading(s) { match(s, /^[ \t]*/); return RLENGTH }
      function is_true(v) {
        if (v ~ /^true/) return 1
        if (v ~ /^false/) return 0
        if (v ~ /0xffffffff/) return 1
        if (v ~ /0x1$/) return 1
        return 0
      }
      function finalize() {
        if (ctype == "activity") {
          if (cname != "") {
            act[cname] = 1
            if (cmain && clauncher && cexported) {
              nlaunch++
              ltype[nlaunch] = "activity"
              lname[nlaunch] = cname
              ltarget[nlaunch] = ""
            }
          }
        } else if (ctype == "activity-alias") {
          nali++
          al_name[nali] = cname
          al_target[nali] = ctarget
          al_ok[nali] = (cmain && clauncher && cexported) ? 1 : 0
        }
        comp = 0
      }
      {
        line = $0
        sub(/\r$/, "", line)
        if (line ~ /^[ \t]*E: /) {
          ind = leading(line)
          sub(/^[ \t]*E: /, "", line)
          kind = line
          sub(/[ \t(].*$/, "", kind)
          if (if_ind >= 0 && ind <= if_ind) if_ind = -1
          if (comp && ind <= comp_ind) finalize()
          node_kind = kind
          node_ind = ind
          if (kind == "application") { app_seen = 1; app_ind = ind }
          if (kind == "activity" || kind == "activity-alias") {
            if (app_seen && ind > app_ind) {
              comp = 1; comp_ind = ind; ctype = kind
              cname = ""; cexported = 0; ctarget = ""; cmain = 0; clauncher = 0
              if_ind = -1
            }
          } else if (comp && kind == "intent-filter" && ind > comp_ind) {
            if_ind = ind
          }
          next
        }
        if (line !~ /^[ \t]*A: / || !comp) next
        sub(/^[ \t]*A: /, "", line)
        eq = index(line, "=")
        if (eq == 0) next
        key = substr(line, 1, eq - 1)
        val = substr(line, eq + 1)
        sub(/\(0x[0-9a-fA-F]+\)$/, "", key)
        sub(/^.*:/, "", key)
        str = ""
        if (match(val, /"[^"]*"/)) str = substr(val, RSTART + 1, RLENGTH - 2)
        if (node_kind == ctype && key == "name") cname = str
        else if (node_kind == ctype && key == "exported") cexported = is_true(val)
        else if (node_kind == ctype && key == "targetActivity") ctarget = str
        else if (node_kind == "action" && if_ind >= 0 && node_ind > if_ind && key == "name" && str == "android.intent.action.MAIN") cmain = 1
        else if (node_kind == "category" && if_ind >= 0 && node_ind > if_ind && key == "name" && str == "android.intent.category.LAUNCHER") clauncher = 1
      }
      END {
        if (comp) finalize()
        for (i = 1; i <= nali; i++) {
          if (al_ok[i] && al_name[i] != "" && al_target[i] != "" && (al_target[i] in act)) {
            nlaunch++
            ltype[nlaunch] = "activity-alias"
            lname[nlaunch] = al_name[i]
            ltarget[nlaunch] = al_target[i]
          }
        }
        if (nlaunch > 0) {
          if (ltype[1] == "activity-alias") print ltype[1] " " lname[1] " -> " ltarget[1]
          else print ltype[1] " " lname[1]
        }
      }
    ' <<<"$XMLTREE")"
    if [[ -n "$LAUNCHER" ]]; then
      pass "có activity khởi chạy: $LAUNCHER (MAIN + LAUNCHER, exported=true)"
    else
      fail "thiếu activity/activity-alias khởi chạy (cần MAIN + LAUNCHER, exported=true, target hợp lệ)"
    fi

    if grep -Eq 'screenOrientation\(0x0101001e\)=0([[:space:]]|$)' <<<"$XMLTREE"; then
      pass "APK khóa màn hình ngang (android:screenOrientation=0)"
    else
      fail "APK không khóa màn hình ngang (cần android:screenOrientation=0)"
    fi
  else
    fail "aapt2 dump xmltree lỗi"
  fi
else
  fail "không tìm thấy aapt2 (đặt ANDROID_SDK_ROOT hoặc AAPT2=...)"
fi

# 5. Chữ ký
SIG_OUT=""
if [[ -n "$APKSIGNER" && -x "$APKSIGNER" ]]; then
  if SIG_OUT="$("$APKSIGNER" verify --verbose --print-certs "$APK" 2>&1)"; then
    if grep -Eq '^Verifies$' <<<"$SIG_OUT"; then
      pass "chữ ký APK hợp lệ (apksigner verify)"
    else
      fail "apksigner không xác nhận chữ ký"
    fi
    SIGNERS="$(awk -F': *' '/^Number of signers:/ { print $2; exit }' <<<"$SIG_OUT")"
    # apksigner cũ: "Signer #1 certificate DN: ..."
    # apksigner 36.1.0: "V3.0 Signer: certificate DN: ..." (có thể cả V3.1/V2 Signer...)
    # Bỏ dòng "Source Stamp Signer certificate DN: ..." vì không phải signer của APK.
    DN_LINES="$(awk '
      /^Source Stamp/ { next }
      /Signer.*certificate DN: / {
        p = index($0, "certificate DN: ")
        print substr($0, p + 16)
      }
    ' <<<"$SIG_OUT")"
    DN=""
    DN_ALL=""
    DN_BAD=0
    while IFS= read -r d; do
      [[ -z "$d" ]] && continue
      [[ -z "$DN" ]] && DN="$d"
      DN_ALL="${DN_ALL:+$DN_ALL | }$d"
      is_debug_dn "$d" || DN_BAD=1
    done <<<"$DN_LINES"
    if [[ "$SIGNERS" == "1" && -n "$DN" && "$DN_BAD" == "0" ]]; then
      pass "ký bằng debug keystore (DN: $DN)"
    else
      fail "không ký bằng debug keystore (số signer: ${SIGNERS:-?}, DN: ${DN_ALL:-không đọc được})"
    fi
  else
    fail "apksigner verify thất bại"
  fi
else
  fail "không tìm thấy apksigner (đặt ANDROID_SDK_ROOT hoặc APKSIGNER=...)"
fi

echo
if ((FAILURES > 0)); then
  echo "APK VERIFY FAILED: $FAILURES/$CHECKS kiểm tra lỗi" >&2
  {
    echo "----- chẩn đoán: aapt2 dump badging -----"
    printf '%s\n' "${BADGING:-<không có>}"
    echo "----- chẩn đoán: aapt2 dump xmltree --file AndroidManifest.xml -----"
    printf '%s\n' "${XMLTREE:-<không có>}"
    echo "----- chẩn đoán: apksigner verify --verbose --print-certs -----"
    printf '%s\n' "${SIG_OUT:-<không có>}"
  } >&2
  exit 1
fi
echo "APK VERIFY PASSED ($CHECKS kiểm tra)"
