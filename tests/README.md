# tests/ — smoke test và kiểm tra APK

Sở hữu: agent_E. Chạy tự động trong GitHub Actions (`.github/workflows/android-debug.yml`), máy không cần cài Godot.

| File | Việc |
|---|---|
| `smoke_test.gd` | Chạy bằng Godot 4.8 headless: kiểm tra đúng engine 4.8, `res://scenes/main.tscn` load được (root `GameRoot` là `Node3D`, có `Camera3D` current và `WorldEnvironment`), `export_presets.cfg` có preset `Android` trỏ đúng `build/tap-vao-le-debug.apk`, package `com.antigem.tapvaole`, bật `arm64-v8a`. |
| `run_smoke.sh` | Import project (`--import`), chạy `smoke_test.gd`, rồi boot thử main scene 5 frame và fail nếu log có lỗi. |
| `verify_apk.sh` | Kiểm tra APK sau export: kích thước, sha256, entry bắt buộc; `aapt2 dump badging` (package, `application-debuggable`); `aapt2 dump xmltree --file AndroidManifest.xml` (có activity hoặc activity-alias khởi chạy: `MAIN` + `LAUNCHER`, `exported=true`, activity-alias phải trỏ `targetActivity` tới activity có thật); `apksigner verify --verbose --print-certs` (`Verifies`, đúng 1 signer, DN là debug keystore: `CN=Android Debug` hoặc `CN=Godot, OU=Godot Engine` của Godot tự tạo). In DN thật; khi fail in kèm nguyên output thật của badging/xmltree/apksigner. Ghi `*.apk.sha256` cạnh APK. |

Lưu ý: Godot 4.8 dùng `<activity-alias>` làm điểm khởi chạy (activity đích `exported=false`), nên `aapt2 dump badging` không in `launchable-activity:` (chỉ có `other-activities`); vì vậy check launcher đọc trực tiếp `AndroidManifest.xml` bằng `aapt2 dump xmltree`.

## Chạy trên máy có Godot 4.8

```bash
GODOT_BIN=/đường/dẫn/Godot_v4.8-stable_linux.x86_64 bash tests/run_smoke.sh
# sau khi export APK:
ANDROID_SDK_ROOT=~/Android/Sdk bash tests/verify_apk.sh build/tap-vao-le-debug.apk
```

## CI làm gì

1. Cài JDK 17 (Temurin) + Android SDK: `platform-tools`, `build-tools;36.1.0`, `platforms;android-36`, `cmdline-tools;latest` (đúng bộ Godot 4.8 cần).
2. Tải Godot 4.8 stable (Linux x64) và template `android_debug.apk` (có cache).
3. Ghi `~/.config/godot/editor_settings-4.8.tres` trỏ `export/android/android_sdk_path` và `export/android/java_sdk_path`.
4. `run_smoke.sh` → `--export-debug "Android" build/tap-vao-le-debug.apk` (ký bằng debug keystore tạo trong CI, biến `GODOT_ANDROID_KEYSTORE_DEBUG_*`) → `verify_apk.sh`.
5. Upload artifact `tap-vao-le-debug-apk` (APK + sha256), giữ 14 ngày.

Workflow chạy khi push lên `main`, nhánh `task/**`, pull request vào `main`, hoặc bấm tay (workflow_dispatch).
