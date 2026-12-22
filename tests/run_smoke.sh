#!/usr/bin/env bash
# Import project + chạy smoke test headless (Godot 4.8).
# Dùng: bash tests/run_smoke.sh [đường-dẫn-godot]
# Không truyền tham số thì lấy biến GODOT_BIN, cuối cùng là "godot" trong PATH.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${1:-${GODOT_BIN:-godot}}"

if [[ "$GODOT" != */* ]]; then
  if ! GODOT="$(command -v "$GODOT")"; then
    echo "Không tìm thấy Godot trong PATH. Truyền đường dẫn hoặc đặt GODOT_BIN." >&2
    exit 1
  fi
fi
if [[ ! -x "$GODOT" ]]; then
  echo "Không chạy được Godot: $GODOT" >&2
  exit 1
fi

cd "$ROOT_DIR"
echo "== Godot: $("$GODOT" --version)"

echo "== Import project (tạo .godot/)"
"$GODOT" --headless --path "$ROOT_DIR" --import

echo "== Smoke test: tests/smoke_test.gd"
"$GODOT" --headless --path "$ROOT_DIR" --script res://tests/smoke_test.gd

echo "== Boot thử main scene 5 frame"
LOG_FILE="${TMPDIR:-/tmp}/tap-vao-le-boot-$$.log"
set +e
"$GODOT" --headless --path "$ROOT_DIR" --quit-after 5 >"$LOG_FILE" 2>&1
BOOT_RC=$?
set -e
cat "$LOG_FILE"
if [[ $BOOT_RC -ne 0 ]]; then
  echo "FAIL: main scene thoát với mã $BOOT_RC" >&2
  rm -f "$LOG_FILE"
  exit 1
fi
if grep -Eq 'SCRIPT ERROR|^ERROR:|USER ERROR' "$LOG_FILE"; then
  echo "FAIL: log khi chạy main scene có lỗi" >&2
  rm -f "$LOG_FILE"
  exit 1
fi
rm -f "$LOG_FILE"

echo "SMOKE RUN PASSED"
