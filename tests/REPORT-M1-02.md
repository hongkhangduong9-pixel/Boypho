# Báo cáo test M1-02 — GitHub Actions build APK debug

- Người làm: agent_E (Kiểm thử viên)
- Nhánh: `task/M1-02-ci-apk` — commit `3b5af6d` (workflow + tests), `d29f4f1` (báo cáo), `015bfb7` (merge M1-01), commit sửa validator sau CI run đầu
- Phạm vi đã sửa: chỉ `.github/` và `tests/`

## 1. Đã làm gì, ở file nào

| File | Nội dung |
|---|---|
| `.github/workflows/android-debug.yml` | Workflow: checkout → JDK 17 Temurin → Android SDK (`platform-tools`, `build-tools;36.1.0`, `platforms;android-36`, `cmdline-tools;latest`) → cache Godot 4.8-stable + template `android_debug.apk` → ghi `~/.config/godot/editor_settings-4.8.tres` (SDK + JDK path) → `tests/run_smoke.sh` → tạo debug keystore trong CI + `godot --headless --export-debug "Android" build/tap-vao-le-debug.apk` → `tests/verify_apk.sh` → upload artifact `tap-vao-le-debug-apk` (APK + `.sha256`, giữ 14 ngày) + job summary. Trigger: push `main`/`task/**`, PR vào `main`, `workflow_dispatch`. |
| `tests/smoke_test.gd` | Chạy bằng Godot 4.8 headless: engine phải là 4.8; `application/run/main_scene = res://scenes/main.tscn`; load + instantiate được, root tên `GameRoot` là `Node3D`, có `Camera3D` đang `current`, có `WorldEnvironment`; `export_presets.cfg` có preset `Android`, `export_path` khớp hằng số và biến `APK_PATH` của workflow, `package/unique_name = com.antigem.tapvaole`, bật `arm64-v8a`. Exit 0/1. |
| `tests/run_smoke.sh` | `--import` → `--script res://tests/smoke_test.gd` → boot thử main scene 5 frame (`--quit-after 5`), fail nếu exit code khác 0 hoặc log có `SCRIPT ERROR` / `ERROR:` / `USER ERROR`. |
| `tests/verify_apk.sh` | Sau export: APK tồn tại, ≥ 10 MB; ghi và in SHA-256; `unzip -Z1` phải có `AndroidManifest.xml`, `classes.dex`, `resources.arsc`, `lib/arm64-v8a/libgodot_android.so`, `assets/assets.sparsepck`; `aapt2 dump badging` phải đúng package, có `application-debuggable`; `aapt2 dump xmltree --file AndroidManifest.xml` phải có activity hoặc activity-alias khởi chạy (`android.intent.action.MAIN` + `android.intent.category.LAUNCHER`, `exported=true`; activity-alias phải trỏ `targetActivity` tới activity có thật trong manifest); `apksigner verify --verbose --print-certs` phải `Verifies`, đúng 1 signer và DN là debug keystore (`CN=Android Debug` của Android/CI hoặc `CN=Godot, OU=Godot Engine` của keystore debug Godot tự tạo). In DN thật khi pass; khi fail in thêm nguyên output thật của badging/xmltree/apksigner. Tự tìm `aapt2`/`apksigner` trong `$ANDROID_SDK_ROOT/build-tools/*` (bản mới nhất), hoặc nhận `AAPT2=`, `APKSIGNER=`. |
| `tests/README.md` | Cách chạy lại trên máy và tóm tắt CI. |

Thông số khớp Godot 4.8 (đối chiếu source tag `4.8-stable`): `DEFAULT_TARGET_SDK_VERSION = 36`, `build-tools/36.1.0`, `platforms/android-36`, `cmdline-tools/latest`, JDK 17; file editor settings là `editor_settings-4.8.tres`; template đặt ở `~/.local/share/godot/export_templates/4.8.stable/` (đã mở đuôi file `.tpz` bằng range request để xác nhận `templates/version.txt = 4.8.stable` và có `templates/android_debug.apk`). Keystore truyền qua biến môi trường `GODOT_ANDROID_KEYSTORE_DEBUG_PATH/USER/PASSWORD` (Godot ưu tiên env hơn preset — đã đối chiếu `EditorExportPreset::get_or_env`).

## 2. Kết quả CI thật

Run #51029766024 trên commit `015bfb7` (push nhánh `task/M1-02-ci-apk`):

| Bước | Kết quả |
|---|---|
| Set up JDK 17, Set up Android SDK (build-tools 36.1.0, platforms;android-36), cache/tải Godot 4.8-stable + template, ghi editor settings | PASS |
| Import project + smoke test (headless) | PASS |
| Export Android debug APK | PASS — APK 26 MB (chỉ còn arm64-v8a), sha256 `e196940c769435d2fd772d4380ef13b0bceb1c808057aa67bb9e43172a50d12c`; Godot gọi `build-tools/36.0.0/apksigner sign --verbose ...` → `Signed` |
| Verify APK | **FAIL 2/12**: `FAIL thiếu launchable-activity`, `FAIL không ký bằng debug keystore` (10 check còn lại ok, gồm `package = com.antigem.tapvaole`, `application-debuggable`, `apksigner verify` = Verifies) |
| Upload APK debug + Write job summary | SKIP (do verify fail) → chưa có artifact `tap-vao-le-debug-apk` |

Run trước đó (#51029354493) fail sớm ở bước export vì chưa có keystore/env — đã bổ sung trong `015bfb7` trước khi run #51029766024 chạy.

## 3. Nguyên nhân 2 check fail và bản sửa

### 3.1. `thiếu launchable-activity` — validator sai, không phải APK sai

- Template `android_debug.apk` của Godot 4.8 (tải thật, giải nén từ tpz) khai báo:
  - `<activity android:name="com.godot.game.GodotApp" android:exported="false">`
  - `<activity-alias android:name="com.godot.game.GodotAppLauncher" android:exported="true" android:targetActivity="com.godot.game.GodotApp">` + `<intent-filter>` có `android.intent.action.MAIN`, `CATEGORY_DEFAULT`, `CATEGORY_LAUNCHER`.
- `aapt2 dump badging` chỉ in `launchable-activity:` cho `<activity>` có intent-filter MAIN+LAUNCHER; với `activity-alias` nó chỉ in `other-activities`. Đã chạy aapt2 thật trên template APK: badging in `package: name='com.godot.game'`, `application-debuggable`, `other-activities`, hoàn toàn không có dòng `launchable-activity:`.
- Sửa: check launcher bằng `aapt2 dump xmltree --file AndroidManifest.xml`, parse cây manifest bằng awk: tìm `activity`/`activity-alias` trong `<application>` có intent-filter chứa đúng `android.intent.action.MAIN` + `android.intent.category.LAUNCHER`, `exported=true`; `activity-alias` phải có `targetActivity` trỏ tới `<activity>` khai báo trong manifest. Parse được cả 2 format của aapt2 (`exported=true/false` kiểu mới và `(type 0x12)0xffffffff` kiểu build-tools 36.x) và attribute có/không namespace.
- Với template thật: pass và in `activity-alias com.godot.game.GodotAppLauncher -> com.godot.game.GodotApp`.

### 3.2. `không ký bằng debug keystore` — cert DN khác `CN=Android Debug`

- Script cũ chỉ in output apksigner khi lệnh `verify` exit code != 0; ở CI `apksigner verify` exit 0 và `Verifies` ok, nên log không có dòng DN → không thấy trực tiếp cert nào. Đã tải full log run #51029766024 (`gh run view --log`) để xác nhận.
- Đối chiếu local: tạo keystore y như CI (`keytool ... -dname "CN=Android Debug,O=Android,C=US"`), ký template APK bằng `apksigner` 36.0.0 rồi verify bằng `apksigner` 36.1.0 đúng như CI → in `Signer #1 certificate DN: CN=Android Debug, O=Android, C=US`; regex cũ `Signer #1 certificate DN:.*CN=Android Debug` khớp. Vậy nếu Godot dùng keystore CI tạo thì check cũ đã pass.
- Suy ra APK ở CI được ký bằng keystore khác. Trong source Godot 4.8 (`platform/android/export/export_plugin.cpp`, `sign_apk()`): debug export lấy keystore theo `get_or_env("keystore/debug", GODOT_ANDROID_KEYSTORE_DEBUG_PATH)`; nếu rỗng thì fallback sang `EDITOR_GET("export/android/debug_keystore")`. Khi chạy headless, `EditorExportPlatformAndroid` khởi tạo và gọi `AndroidSDKManager::create_editor_debug_keystore_if_needed()` (`editor/export/android_sdk_manager.cpp`): nếu chưa có thì tự tạo keystore debug bằng keytool với `-dname "cn=Godot, ou=Godot Engine, o=Stichting Godot, c=NL"`. Ký thử template bằng keystore này rồi verify → in `Signer #1 certificate DN: CN=Godot, OU=Godot Engine, O=Stichting Godot, C=NL` → regex cũ fail đúng như CI.
- Chưa xác nhận chắc chắn vì sao ở CI `GODOT_ANDROID_KEYSTORE_DEBUG_*` không được dùng (env đã export đúng tên, `get_or_env` ưu tiên env; local không chạy lại được Godot 4.8 export: máy ARM, binary Linux arm64 crash khi chạy qua proot). Vì vậy bản sửa không đoán bừa: in DN thật ra log và nhận diện cả 2 debug keystore.
- Sửa: check chữ ký giờ yêu cầu `Verifies` + `Number of signers: 1` + DN debug hợp lệ:
  - `CN=Android Debug` (keystore Android/CI tạo bằng keytool), hoặc
  - `CN=Godot` + `OU=Godot Engine` (keystore debug do Godot tự tạo).
  Dòng `ok` in kèm DN thật: `ký bằng debug keystore (DN: ...)`. Fail in kèm `số signer: ..., DN: ...`.
- Lần chạy tới: nếu log ghi `DN: CN=Android Debug, ...` thì keystore CI đã được dùng; nếu ghi `DN: CN=Godot, OU=Godot Engine, ...` thì Godot đã fallback sang keystore debug của engine (vẫn là debug keystore, APK vẫn cài được).
- Mọi trường hợp FAIL: cuối log in thêm 3 block output thật (`aapt2 dump badging`, `aapt2 dump xmltree --file AndroidManifest.xml`, `apksigner verify --verbose --print-certs`) để lần sau không phải mò.

## 4. Kiểm tra local sau khi sửa

| Kiểm tra | Cách làm | Kết quả |
|---|---|---|
| Cú pháp | `bash -n tests/verify_apk.sh` | PASS |
| Format thật | Template APK Godot 4.8 thật + `aapt2` thật + `apksigner` 36.1.0 thật (Java 17) + keystore kiểu CI | 11/12 ok; chỉ fail `thiếu assets/assets.sparsepck` (template gốc không có); pass check launcher (`activity-alias com.godot.game.GodotAppLauncher -> com.godot.game.GodotApp`) và DN (`CN=Android Debug, O=Android, C=US`) |
| 21 ca có/không với stub aapt2/apksigner, chạy trong Ubuntu 24.04 (bash 5.2 + mawk 1.3.4 + GNU coreutils — giống runner) | 4 ca đúng: kiểu cũ (build-tools 36.x), kiểu mới (aapt2 mới), launcher là `activity` thường, DN `CN=Godot`; 17 ca sai: thiếu LAUNCHER, thiếu MAIN, alias `exported=false` (2 format), alias trỏ target không tồn tại, chỉ receiver có MAIN+LAUNCHER, launcher ngoài `<application>`, sai package, thiếu `application-debuggable`, badging lỗi, xmltree lỗi, cert release, thiếu DN, 2 signer, apksigner `DOES NOT VERIFY`, thiếu aapt2, thiếu apksigner | 21/21 PASS — ca sai fail đúng check, exit 1, có block chẩn đoán; ca đúng 12/12 ok |
| Workflow + các file khác | `actionlint 1.7.12`, `bash -n tests/run_smoke.sh`, block `run:` của workflow | PASS (không đổi workflow từ run #51029766024) |

## 5. Lỗi / giới hạn còn lại

- Chưa xác định chắc chắn cert nào đã ký APK ở CI (xem 3.2) — log run tới sẽ in DN thật; nếu vẫn fail, block chẩn đoán sẽ có nguyên output apksigner/aapt2.
- Chưa cài thử APK lên máy thật (chưa có artifact do verify fail); làm sau khi CI xanh.
- `#24` chưa đóng: cần Leader review + push commit sửa validator + rerun CI xanh + artifact `tap-vao-le-debug-apk` tồn tại.
- Sau mốc 1: thêm cache/secret ký release, test cài đặt APK trên máy thật; giữ workflow này làm cổng kiểm tra cho các mốc sau.
