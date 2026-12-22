# Báo cáo test M1-02 — GitHub Actions build APK debug

- Người làm: agent_E (Kiểm thử viên)
- Nhánh: `task/M1-02-ci-apk` (tách từ `task/M1-01-project-shell`), commit `3b5af6d` + commit thêm báo cáo này
- Phạm vi đã sửa: chỉ `.github/` và `tests/`

## 1. Đã làm gì, ở file nào

| File | Nội dung |
|---|---|
| `.github/workflows/android-debug.yml` | Workflow: checkout → JDK 17 Temurin → Android SDK (`platform-tools`, `build-tools;36.1.0`, `platforms;android-36`, `cmdline-tools;latest`) → cache Godot 4.8-stable + template `android_debug.apk` → ghi `~/.config/godot/editor_settings-4.8.tres` (SDK + JDK path) → `tests/run_smoke.sh` → tạo debug keystore trong CI + `godot --headless --export-debug "Android" build/tap-vao-le-debug.apk` → `tests/verify_apk.sh` → upload artifact `tap-vao-le-debug-apk` (APK + `.sha256`, giữ 14 ngày) + job summary. Trigger: push `main`/`task/**`, PR vào `main`, `workflow_dispatch`. |
| `tests/smoke_test.gd` | Chạy bằng Godot 4.8 headless: engine phải là 4.8; `application/run/main_scene = res://scenes/main.tscn`; load + instantiate được, root tên `GameRoot` là `Node3D`, có `Camera3D` đang `current`, có `WorldEnvironment`; `export_presets.cfg` có preset `Android`, `export_path` khớp hằng số và biến `APK_PATH` của workflow, `package/unique_name = com.antigem.tapvaole`, bật `arm64-v8a`. Exit 0/1. |
| `tests/run_smoke.sh` | `--import` → `--script res://tests/smoke_test.gd` → boot thử main scene 5 frame (`--quit-after 5`), fail nếu exit code khác 0 hoặc log có `SCRIPT ERROR` / `ERROR:` / `USER ERROR`. |
| `tests/verify_apk.sh` | Sau export: APK tồn tại, ≥ 10 MB; ghi và in SHA-256; `unzip -Z1` phải có `AndroidManifest.xml`, `classes.dex`, `resources.arsc`, `lib/arm64-v8a/libgodot_android.so`, `assets/assets.sparsepck`; `aapt2 dump badging` phải đúng package, có `application-debuggable`, có `launchable-activity`; `apksigner verify` phải `Verifies` + cert `CN=Android Debug`. Tự tìm `aapt2`/`apksigner` trong `$ANDROID_SDK_ROOT/build-tools/*` (bản mới nhất), hoặc nhận `AAPT2=`, `APKSIGNER=`. |
| `tests/README.md` | Cách chạy lại trên máy và tóm tắt CI. |

Thông số khớp Godot 4.8 (đối chiếu source tag `4.8-stable`): `DEFAULT_TARGET_SDK_VERSION = 36`, `build-tools/36.1.0`, `platforms/android-36`, `cmdline-tools/latest`, JDK 17; file editor settings là `editor_settings-4.8.tres`; template đặt ở `~/.local/share/godot/export_templates/4.8.stable/` (đã mở đuôi file `.tpz` bằng range request để xác nhận `templates/version.txt = 4.8.stable` và có `templates/android_debug.apk`). Keystore truyền qua biến môi trường `GODOT_ANDROID_KEYSTORE_DEBUG_PATH/USER/PASSWORD` (Godot ưu tiên env hơn preset — đã đối chiếu `EditorExportPreset::get_or_env`).

## 2. Đã test thế nào và kết quả

| Kiểm tra | Cách làm | Kết quả |
|---|---|---|
| Cú pháp YAML + biểu thức Actions | `actionlint 1.7.12` (binary thật, chạy trên máy) | PASS, 0 lỗi |
| Cú pháp shell | `bash -n tests/run_smoke.sh tests/verify_apk.sh` và `bash -n` từng block `run:` trích từ workflow (6 block) | PASS cả 6 |
| Block "Configure Godot editor settings" | Chạy thật với `$HOME`, `$ANDROID_SDK_ROOT`, `$JAVA_HOME` giả | PASS, sinh đúng file `.tres` 2 dòng cần thiết |
| `verify_apk.sh` — ca đúng | APK giả 10 MB (đủ 5 entry) + stub `aapt2`/`apksigner` in đúng format thật | PASS 12/12 check, ghi file `.sha256`; cũng pass khi tự dò SDK trong `$ANDROID_SDK_ROOT/build-tools` |
| `verify_apk.sh` — ca xấu | Thiếu `assets/assets.sparsepck`; thiếu `application-debuggable`; APK < 10 MB; `apksigner` fail; sai `ANDROID_PACKAGE`; không có APK; không có aapt2/apksigner | FAIL đúng như mong đợi ở từng ca (exit 1, nêu rõ check lỗi) |
| URL tải Godot | `curl -I` tới `Godot_v4.8-stable_linux.x86_64.zip` (67 MB) và `Godot_v4.8-stable_export_templates.tpz` (1.35 GB) | HTTP 200, đúng tên file |
| Phiên bản action | GitHub API `releases/latest`: `actions/checkout@v7`, `setup-java@v6`, `upload-artifact@v7`, `android-actions/setup-android@v4`, `actions/cache@v6`; đã đọc `action.yml` để khớp input | Dùng bản major mới nhất |

## 3. Lỗi / giới hạn còn lại

- **Chưa chạy được Godot 4.8 thật và chưa có CI run nào**: repo `game1` chưa có remote GitHub. Máy này là Android aarch64, không có Godot và không chạy được binary Linux glibc (đã thử tải `Godot_v4.8-stable_linux.arm64`, thiếu `/lib/ld-linux-aarch64.so.1`). Vì vậy `smoke_test.gd` mới được rà kỹ bằng mắt + đối chiếu API Godot 4.8, **chưa được engine thực thi**; workflow cũng chưa xanh lần nào.
- Chưa tạo được APK thật, nên các giả định cần CI xác nhận: (a) format `editor_settings-4.8.tres` tối giản được Godot 4.8 nạp khi export headless (đã đối chiếu source: Godot tìm đúng tên file này, và bản tối giản chỉ có `android_sdk_path` đang được action `firebelley/godot-export` dùng sẵn); (b) `aapt2 dump badging` của build-tools 36.1.0 in đúng `package: name='com.antigem.tapvaole'` và `application-debuggable` (đã đối chiếu source AOSP `DumpManifest.cpp`); (c) template tpz 1.35 GB tải trong ~30–60 s trên runner (có cache cho lần sau).
- `#24` chưa đóng: chỉ đóng khi workflow chạy xanh và artifact APK tồn tại, cài được.

## 4. Đề xuất / cần để chạy CI

1. User tạo repo GitHub và cho URL; duyệt việc push nhánh `task/M1-02-ci-apk` (và `task/M1-01-project-shell`, `main`).
2. Leader merge M1-01 trước (nhánh M1-02 đang dựa trên M1-01 vì cần `project.godot`, `scenes/main.tscn`, `export_presets.cfg` để test); sau đó M1-02 chỉ thêm `.github/` + `tests/`.
3. Có URL: push → xem run "Android debug APK" → tải artifact `tap-vao-le-debug-apk` → gửi user link + checklist test trên điện thoại. Nếu bước nào đỏ, tôi sửa trong `.github/`/`tests/` (hoặc báo Leader nếu lỗi nằm ở `export_presets.cfg`/project).
4. Sau mốc 1: thêm cache/secret ký release và test cài đặt APK lên máy thật; giữ workflow này làm cổng kiểm tra cho các mốc sau (smoke test sẽ mở rộng dần theo tiêu chí game).
