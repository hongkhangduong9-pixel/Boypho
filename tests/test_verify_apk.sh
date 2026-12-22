#!/usr/bin/env bash
# Regression test cho tests/verify_apk.sh — không cần Android SDK, Godot hay APK thật.
# Stub aapt2/apksigner in lại output thật đã chụp:
#   - fixtures/badging-ci.txt, fixtures/xmltree-ci.txt, fixtures/apksigner-v30-ci.txt:
#     output thật của CI run #51042169606 (commit 0a3d5ac, nhánh task/M1-02-ci-apk,
#     build-tools 36.1.0); apksigner in format mới "V3.0 Signer: certificate DN: ...".
#   - fixtures/apksigner-signer1.txt: output thật của apksigner 36.1.0 (format cũ
#     "Signer #1 certificate DN: ...") trên APK ký bằng keystore kiểu CI.
# Dùng: bash tests/test_verify_apk.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERIFY="$HERE/verify_apk.sh"
FIX="$HERE/fixtures"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/verify-apk-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

# 1. APK giả >= 10 MB, đủ 5 entry bắt buộc (unzip + sha256 chạy thật).
mkdir -p "$TMP/apk/lib/arm64-v8a" "$TMP/apk/assets"
for entry in AndroidManifest.xml classes.dex resources.arsc \
  lib/arm64-v8a/libgodot_android.so assets/assets.sparsepck; do
  printf 'x' >"$TMP/apk/$entry"
done
head -c $((11 * 1024 * 1024)) /dev/zero >"$TMP/apk/filler.bin"
(cd "$TMP/apk" && zip -q -0 -r "$TMP/app.apk" .)

# 2. Stub aapt2/apksigner: in file output thật theo biến môi trường.
# Shebang lấy theo $BASH hiện tại (Termux không có /usr/bin/env, Linux thì có).
{
  printf '#!%s\n' "$BASH"
  cat <<'EOF'
case "${1:-} ${2:-}" in
  "dump badging") cat "${STUB_BADGING:?}"; exit "${STUB_BADGING_RC:-0}" ;;
  "dump xmltree") cat "${STUB_XMLTREE:?}"; exit "${STUB_XMLTREE_RC:-0}" ;;
esac
echo "stub aapt2: tham số lạ: $*" >&2
exit 2
EOF
} >"$TMP/aapt2"
{
  printf '#!%s\n' "$BASH"
  cat <<'EOF'
cat "${STUB_SIG:?}"
exit "${STUB_SIG_RC:-0}"
EOF
} >"$TMP/apksigner"
chmod +x "$TMP/aapt2" "$TMP/apksigner"

# 3. Biến thể đúng/sai dựng từ output thật.
# DN của V3.0 Signer là keystore debug Godot tự tạo -> vẫn hợp lệ.
sed 's/^V3\.0 Signer: certificate DN: .*/V3.0 Signer: certificate DN: CN=Godot, OU=Godot Engine, O=Stichting Godot, C=NL/' \
  "$FIX/apksigner-v30-ci.txt" >"$TMP/sig-v30-godot.txt"
# DN release -> phải fail.
sed 's/^V3\.0 Signer: certificate DN: .*/V3.0 Signer: certificate DN: CN=Tap Vao Le, O=Antigem, C=VN/' \
  "$FIX/apksigner-v30-ci.txt" >"$TMP/sig-v30-release.txt"
# Không có dòng DN nào -> phải fail.
grep -v 'certificate DN:' "$FIX/apksigner-v30-ci.txt" >"$TMP/sig-v30-nodn.txt"
# 2 signer (cùng DN debug) -> phải fail vì Number of signers != 1.
sed 's/^Number of signers: 1$/Number of signers: 2/' "$FIX/apksigner-v30-ci.txt" |
  awk '1; /^V3\.0 Signer: certificate DN:/ { print }' >"$TMP/sig-v30-twosigners.txt"
# Có thêm Source Stamp Signer (không phải signer của APK) -> bỏ qua, vẫn pass.
{
  cat "$FIX/apksigner-v30-ci.txt"
  echo 'Source Stamp Signer certificate DN: CN=Release Stamp, O=Other, C=US'
} >"$TMP/sig-v30-stamp.txt"
# Có thêm V3.1 Signer DN release (key rotation) dù Number of signers: 1 -> fail.
{
  cat "$FIX/apksigner-v30-ci.txt"
  echo 'V3.1 Signer: certificate DN: CN=Release Key, O=Antigem, C=VN'
} >"$TMP/sig-v30-rotation.txt"
# Make a landscape counterpart of the real pre-fix manifest fixture by changing
# only Godot's screenOrientation value. CI also checks a freshly exported APK.
sed 's/screenOrientation(0x0101001e)=1/screenOrientation(0x0101001e)=0/' \
  "$FIX/xmltree-ci.txt" >"$TMP/xmltree-landscape.txt"
if ! grep -Eq 'screenOrientation\(0x0101001e\)=0([[:space:]]|$)' "$TMP/xmltree-landscape.txt"; then
  echo "FAIL [fixture_landscape] không tạo được fixture screenOrientation=0" >&2
  exit 1
fi
sed 's/:exported(0x01010010)=true/:exported(0x01010010)=false/' \
  "$TMP/xmltree-landscape.txt" >"$TMP/xmltree-landscape-alias-not-exported.txt"

# 4. Chạy từng ca. Đặt CASE_SIG / CASE_XMLTREE trước khi gọi để đổi fixture.
TOTAL=0
BAD=0
CASE_SIG=""
CASE_XMLTREE=""

run_check() {
  local name="$1" want_rc="$2" want_ok="$3"
  shift 3
  local out rc=0 errs=() line okc
  out="$(AAPT2="$TMP/aapt2" APKSIGNER="$TMP/apksigner" \
    STUB_BADGING="$FIX/badging-ci.txt" \
    STUB_XMLTREE="${CASE_XMLTREE:-$TMP/xmltree-landscape.txt}" \
    STUB_SIG="${CASE_SIG:-$FIX/apksigner-v30-ci.txt}" \
    bash "$VERIFY" "$TMP/app.apk" 2>&1)" || rc=$?
  CASE_SIG=""
  CASE_XMLTREE=""

  okc="$(grep -c '^  ok   ' <<<"$out" || true)"
  [[ "$rc" == "$want_rc" ]] || errs+=("rc=$rc (mong đợi $want_rc)")
  [[ "$okc" == "$want_ok" ]] || errs+=("số dòng ok=$okc (mong đợi $want_ok)")
  for line in "$@"; do
    grep -Fq -- "$line" <<<"$out" || errs+=("thiếu: $line")
  done
  if [[ "$want_rc" != "0" ]]; then
    grep -Fq -- "APK VERIFY FAILED:" <<<"$out" || errs+=("thiếu dòng APK VERIFY FAILED")
    grep -Fq -- "----- chẩn đoán: apksigner verify --verbose --print-certs -----" <<<"$out" ||
      errs+=("thiếu block chẩn đoán apksigner")
  fi

  TOTAL=$((TOTAL + 1))
  if (( ${#errs[@]} == 0 )); then
    printf 'ok   [%s]\n' "$name"
  else
    BAD=$((BAD + 1))
    printf 'FAIL [%s] %s\n' "$name" "${errs[*]}" >&2
    awk 'NR <= 40 { print "      " $0 }' <<<"$out" >&2
  fi
}

run_check ci_v30_android_debug_landscape 0 13 \
  "ok   ký bằng debug keystore (DN: CN=Android Debug, O=Android, C=US)" \
  "ok   có activity khởi chạy: activity-alias com.godot.game.GodotAppLauncher -> com.godot.game.GodotApp (MAIN + LAUNCHER, exported=true)" \
  "ok   APK khóa màn hình ngang (android:screenOrientation=0)" \
  "APK VERIFY PASSED (13 kiểm tra)"

CASE_SIG="$FIX/apksigner-signer1.txt"
run_check signer1_format_cu 0 13 \
  "ok   ký bằng debug keystore (DN: CN=Android Debug, O=Android, C=US)" \
  "APK VERIFY PASSED (13 kiểm tra)"

CASE_SIG="$TMP/sig-v30-godot.txt"
run_check v30_dn_godot 0 13 \
  "ok   ký bằng debug keystore (DN: CN=Godot, OU=Godot Engine, O=Stichting Godot, C=NL)" \
  "APK VERIFY PASSED (13 kiểm tra)"

CASE_SIG="$TMP/sig-v30-stamp.txt"
run_check v30_bo_source_stamp 0 13 \
  "ok   ký bằng debug keystore (DN: CN=Android Debug, O=Android, C=US)" \
  "APK VERIFY PASSED (13 kiểm tra)"

CASE_SIG="$TMP/sig-v30-release.txt"
run_check v30_dn_release 1 12 \
  "FAIL không ký bằng debug keystore (số signer: 1, DN: CN=Tap Vao Le, O=Antigem, C=VN)"

CASE_SIG="$TMP/sig-v30-nodn.txt"
run_check v30_thieu_dn 1 12 \
  "FAIL không ký bằng debug keystore (số signer: 1, DN: không đọc được)"

CASE_SIG="$TMP/sig-v30-twosigners.txt"
run_check v30_hai_signer 1 12 \
  "FAIL không ký bằng debug keystore (số signer: 2, DN: CN=Android Debug, O=Android, C=US | CN=Android Debug, O=Android, C=US)"

CASE_SIG="$TMP/sig-v30-rotation.txt"
run_check v30_them_v31_release 1 12 \
  "FAIL không ký bằng debug keystore (số signer: 1, DN: CN=Android Debug, O=Android, C=US | CN=Release Key, O=Antigem, C=VN)"

CASE_XMLTREE="$TMP/xmltree-landscape-alias-not-exported.txt"
run_check alias_exported_false 1 12 \
  "FAIL thiếu activity/activity-alias khởi chạy"

CASE_XMLTREE="$FIX/xmltree-ci.txt"
run_check portrait_manifest_rejected 1 12 \
  "FAIL APK không khóa màn hình ngang (cần android:screenOrientation=0)"

echo
echo "Tổng: $TOTAL ca, lỗi: $BAD"
(( BAD == 0 ))
