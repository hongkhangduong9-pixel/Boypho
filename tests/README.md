# tests/ — smoke test và kiểm tra APK

Sở hữu mặc định: agent_E; M2-05 hiện do agent_A tiếp quản. Chạy tự động trong GitHub Actions (`.github/workflows/android-debug.yml`), máy không cần cài Godot.

| File | Việc |
|---|---|
| `smoke_test.gd` | Chạy bằng Godot 4.8 headless: kiểm tra đúng engine 4.8, project orientation là landscape (`display/window/handheld/orientation=0`), `res://scenes/main.tscn` load được (root `GameRoot` là `Node3D`, có `Camera3D` current và `WorldEnvironment`), `export_presets.cfg` có preset `Android` trỏ đúng `build/tap-vao-le-debug.apk`, package `com.antigem.tapvaole`, bật `arm64-v8a`. |
| `m2_integration_test.gd` | Headless integration checks: scene/API/signal wiring, steering-wheel-brake visual hooks, pause/resume, deterministic scenery from the same seed, no dynamic world lights, and 100 km of pooled-road movement without gaps or out-of-range segments. |
| `m3_gameplay_test.gd` | Checks pursuit recovery/hits, caught and hard-crash one-shot signals, score components, near-miss combo decay, score lock after finish, and reset. |
| `m4_truck_buff_test.gd` | Checks misalignment abort, three-second aligned ride, flight start/landing distance, Nitro/helmet/magnet effects and expiry, plus reset notifications. |
| `m6_player_feel_test.gd` | Checks 50 km/h normal speed, wheelie acceleration and 200 km/h cap, coast/brake response, stronger low-speed steering, high-speed steering difficulty and speed-dependent camera/FOV. |
| `m6_playtest_feedback_test.gd` | Checks bright two-sided lamps without dynamic lights, compact translucent pulsing hazard warnings, wind streak thresholds/reset, and the police position inside the chase-camera frame as pursuit gap changes. |
| `run_smoke.sh` | Import project (`--import`), chạy `smoke_test.gd`, rồi boot thử main scene 5 frame và fail nếu log có lỗi. |
| `verify_apk.sh` | Kiểm tra APK sau export: kích thước, sha256, entry bắt buộc; `aapt2 dump badging` (package, `application-debuggable`); `aapt2 dump xmltree --file AndroidManifest.xml` (có activity hoặc activity-alias khởi chạy: `MAIN` + `LAUNCHER`, `exported=true`, activity-alias phải trỏ `targetActivity` tới activity có thật; activity phải khóa ngang với `screenOrientation=0`); `apksigner verify --verbose --print-certs` (`Verifies`, đúng 1 signer, DN là debug keystore: `CN=Android Debug` hoặc `CN=Godot, OU=Godot Engine` của Godot tự tạo). Đọc được cả 2 format của apksigner: `Signer #1 certificate DN: ...` và `V3.0 Signer: certificate DN: ...` (bỏ qua dòng `Source Stamp ...`); mọi DN signer đều phải là debug. In DN thật; khi fail in kèm nguyên output thật của badging/xmltree/apksigner. Ghi `*.apk.sha256` cạnh APK. |
| `test_verify_apk.sh` | Regression test cho `verify_apk.sh`, không cần Android SDK/Godot/APK thật: stub `aapt2`/`apksigner` in lại output trong `fixtures/`, chạy 10 ca gồm landscape pass, portrait fail, format mới/cũ của apksigner, DN Godot, bỏ qua Source Stamp và các lỗi signer/launcher. Cần `bash`, `zip`, `unzip`, `sha256sum`, `awk`. |
| `fixtures/` | Output thật dùng cho regression test: `badging-ci.txt`, `xmltree-ci.txt` (output portrait thật, dùng để kiểm tra phải fail), `apksigner-v30-ci.txt` (CI run #51042169606), `apksigner-signer1.txt` (apksigner 36.1.0 local, format cũ). Test tạo biến thể landscape bằng cách đổi duy nhất `screenOrientation` từ `1` sang `0`; workflow còn kiểm tra trực tiếp manifest APK vừa export. |

Lưu ý: Godot 4.8 dùng `<activity-alias>` làm điểm khởi chạy (activity đích `exported=false`), nên `aapt2 dump badging` không in `launchable-activity:` (chỉ có `other-activities`); vì vậy check launcher đọc trực tiếp `AndroidManifest.xml` bằng `aapt2 dump xmltree`. `apksigner` trong build-tools 36.1.0 trên runner CI in DN theo scheme (`V3.0 Signer: certificate DN: ...`), khác bản 36.1.0 tải local (`Signer #1 certificate DN: ...`) — validator nhận cả 2.

## Chạy trên máy có Godot 4.8

```bash
GODOT_BIN=/đường/dẫn/Godot_v4.8-stable_linux.x86_64 bash tests/run_smoke.sh
# M2 scene/API, visual hook and long road-loop checks:
"$GODOT_BIN" --headless --path . --script res://tests/m2_integration_test.gd
# M3 pursuit, crash and scoring checks:
"$GODOT_BIN" --headless --path . --script res://tests/m3_gameplay_test.gd
# M4 truck ride and buff checks:
"$GODOT_BIN" --headless --path . --script res://tests/m4_truck_buff_test.gd
# M6 speed, steering and camera checks:
"$GODOT_BIN" --headless --path . --script res://tests/m6_player_feel_test.gd
# M6 lamps, warnings, wind and police chase visibility checks:
"$GODOT_BIN" --headless --path . --script res://tests/m6_playtest_feedback_test.gd
# sau khi export APK:
ANDROID_SDK_ROOT=~/Android/Sdk bash tests/verify_apk.sh build/tap-vao-le-debug.apk
# regression test cho validator (không cần SDK):
bash tests/test_verify_apk.sh
```

## CI làm gì

1. Cài JDK 17 (Temurin) + Android SDK: `platform-tools`, `build-tools;36.1.0`, `platforms;android-36`, `cmdline-tools;latest` (đúng bộ Godot 4.8 cần).
2. Tải Godot 4.8 stable (Linux x64) và template `android_debug.apk` (có cache).
3. Ghi `~/.config/godot/editor_settings-4.8.tres` trỏ `export/android/android_sdk_path` và `export/android/java_sdk_path`.
4. `run_smoke.sh` → `m2_integration_test.gd` (integration và world loop 100 km) → `m3_gameplay_test.gd` (truy đuổi, crash và điểm) → `m4_truck_buff_test.gd` (ride và buff) → `m6_player_feel_test.gd` (tốc độ, lái và camera) → `m6_playtest_feedback_test.gd` (đèn, cảnh báo, gió và CSGT) → `test_verify_apk.sh` → `--export-debug "Android" build/tap-vao-le-debug.apk` → `verify_apk.sh`.
5. Upload artifact `tap-vao-le-debug-apk` (APK + sha256), giữ 14 ngày.

Workflow chạy khi push lên `main`, nhánh `task/**`, pull request vào `main`, hoặc bấm tay (workflow_dispatch).
