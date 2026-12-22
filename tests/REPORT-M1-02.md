# Báo cáo test M1-02 — GitHub Actions build APK debug

- Người làm: agent_E (Kiểm thử viên)
- Nhánh: `task/M1-02-ci-apk` — commit `3b5af6d` (workflow + tests), `d29f4f1` (báo cáo), `015bfb7` (merge M1-01), `0a3d5ac` (sửa check launcher + DN), `34cb4b0` (đọc format `V3.0 Signer: certificate DN:` + regression test), commit sau `34cb4b0` (thêm regression test vào workflow)
- Phạm vi đã sửa: chỉ `.github/` và `tests/`

## 1. Đã làm gì, ở file nào

| File | Nội dung |
|---|---|
| `.github/workflows/android-debug.yml` | Workflow: checkout → JDK 17 Temurin → Android SDK (`platform-tools`, `build-tools;36.1.0`, `platforms;android-36`, `cmdline-tools;latest`) → cache Godot 4.8-stable + template `android_debug.apk` → ghi `~/.config/godot/editor_settings-4.8.tres` (SDK + JDK path) → `tests/run_smoke.sh` → `tests/test_verify_apk.sh` (regression test validator, không cần SDK) → tạo debug keystore trong CI + `godot --headless --export-debug "Android" build/tap-vao-le-debug.apk` → `tests/verify_apk.sh` → upload artifact `tap-vao-le-debug-apk` (APK + `.sha256`, giữ 14 ngày) + job summary. Trigger: push `main`/`task/**`, PR vào `main`, `workflow_dispatch`. |
| `tests/smoke_test.gd` | Chạy bằng Godot 4.8 headless: engine phải là 4.8; `application/run/main_scene = res://scenes/main.tscn`; load + instantiate được, root tên `GameRoot` là `Node3D`, có `Camera3D` đang `current`, có `WorldEnvironment`; `export_presets.cfg` có preset `Android`, `export_path` khớp hằng số và biến `APK_PATH` của workflow, `package/unique_name = com.antigem.tapvaole`, bật `arm64-v8a`. Exit 0/1. |
| `tests/run_smoke.sh` | `--import` → `--script res://tests/smoke_test.gd` → boot thử main scene 5 frame (`--quit-after 5`), fail nếu exit code khác 0 hoặc log có `SCRIPT ERROR` / `ERROR:` / `USER ERROR`. |
| `tests/verify_apk.sh` | Sau export: APK tồn tại, ≥ 10 MB; ghi và in SHA-256; `unzip -Z1` phải có `AndroidManifest.xml`, `classes.dex`, `resources.arsc`, `lib/arm64-v8a/libgodot_android.so`, `assets/assets.sparsepck`; `aapt2 dump badging` phải đúng package, có `application-debuggable`; `aapt2 dump xmltree --file AndroidManifest.xml` phải có activity hoặc activity-alias khởi chạy (`android.intent.action.MAIN` + `android.intent.category.LAUNCHER`, `exported=true`; activity-alias phải trỏ `targetActivity` tới activity có thật trong manifest); `apksigner verify --verbose --print-certs` phải `Verifies`, đúng 1 signer, mọi DN signer đều là debug keystore (`CN=Android Debug` của Android/CI hoặc `CN=Godot, OU=Godot Engine` của keystore debug Godot tự tạo). Đọc được cả 2 format: `Signer #1 certificate DN: ...` và `V3.0 Signer: certificate DN: ...` (bỏ qua dòng `Source Stamp ...` vì không phải signer của APK). In DN thật khi pass; khi fail in thêm nguyên output thật của badging/xmltree/apksigner. Tự tìm `aapt2`/`apksigner` trong `$ANDROID_SDK_ROOT/build-tools/*` (bản mới nhất), hoặc nhận `AAPT2=`, `APKSIGNER=`. |
| `tests/test_verify_apk.sh` | Regression test cho `verify_apk.sh`, không cần Android SDK/Godot/APK thật: stub `aapt2`/`apksigner` in lại output thật trong `fixtures/`, tự tạo APK giả ≥ 10 MB đủ entry; 9 ca có/không. Workflow chạy step này sau smoke test, trước bước export APK. |
| `tests/fixtures/` | Output thật dùng cho regression test: `badging-ci.txt`, `xmltree-ci.txt`, `apksigner-v30-ci.txt` (CI run #51042169606, commit `0a3d5ac`), `apksigner-signer1.txt` (apksigner 36.1.0 local, format cũ `Signer #1`). |
| `tests/README.md` | Cách chạy lại trên máy + regression test, tóm tắt CI. |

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

Run #51042169606 trên commit `0a3d5ac` (Leader push + rerun):

| Bước | Kết quả |
|---|---|
| Set up JDK/SDK, cache Godot + template, editor settings, import + smoke test | PASS |
| Export Android debug APK | PASS |
| Verify APK | **FAIL 1/12** — launcher đã PASS: `ok có activity khởi chạy: activity-alias com.godot.game.GodotAppLauncher -> com.godot.game.GodotApp (MAIN + LAUNCHER, exported=true)`; cert FAIL: `không ký bằng debug keystore (số signer: 1, DN: không đọc được)`. Block chẩn đoán in output thật của `apksigner`: `Number of signers: 1`, `V3.0 Signer: certificate DN: CN=Android Debug, O=Android, C=US` (kèm dòng `Verified using v3.2 scheme ...` — bản apksigner trên runner mới hơn bản tải local) |
| Upload APK debug + Write job summary | SKIP → chưa có artifact |

## 3. Nguyên nhân các check fail và bản sửa

### 3.1. `thiếu launchable-activity` — validator sai, không phải APK sai (đã fix ở `0a3d5ac`, CI xác nhận PASS)

- Template `android_debug.apk` của Godot 4.8 (tải thật, giải nén từ tpz) khai báo:
  - `<activity android:name="com.godot.game.GodotApp" android:exported="false">`
  - `<activity-alias android:name="com.godot.game.GodotAppLauncher" android:exported="true" android:targetActivity="com.godot.game.GodotApp">` + `<intent-filter>` có `android.intent.action.MAIN`, `CATEGORY_DEFAULT`, `CATEGORY_LAUNCHER`.
- `aapt2 dump badging` chỉ in `launchable-activity:` cho `<activity>` có intent-filter MAIN+LAUNCHER; với `activity-alias` nó chỉ in `other-activities`. Đã chạy aapt2 thật trên template APK: badging in `package: name='com.godot.game'`, `application-debuggable`, `other-activities`, hoàn toàn không có dòng `launchable-activity:`.
- Sửa: check launcher bằng `aapt2 dump xmltree --file AndroidManifest.xml`, parse cây manifest bằng awk: tìm `activity`/`activity-alias` trong `<application>` có intent-filter chứa đúng `android.intent.action.MAIN` + `android.intent.category.LAUNCHER`, `exported=true`; `activity-alias` phải có `targetActivity` trỏ tới `<activity>` khai báo trong manifest. Parse được cả 2 format của aapt2 (`exported=true/false` kiểu mới và `(type 0x12)0xffffffff` kiểu build-tools 36.x) và attribute có/không namespace.
- Run #51042169606 xác nhận trên APK thật: `ok có activity khởi chạy: activity-alias com.godot.game.GodotAppLauncher -> com.godot.game.GodotApp (MAIN + LAUNCHER, exported=true)`.

### 3.2. `không ký bằng debug keystore` — apksigner 36.1.0 trên runner in `V3.0 Signer: certificate DN:`

- Run #51029766024: script cũ chỉ in output apksigner khi lệnh `verify` exit code != 0; ở CI `apksigner verify` exit 0 và `Verifies` ok, nên log không có dòng DN. Báo cáo trước suy đoán Godot fallback sang keystore tự tạo `CN=Godot` — **sai**.
- Run #51042169606 (sau khi `0a3d5ac` in chẩn đoán) cho thấy output thật:
  ```
  Number of signers: 1
  V3.0 Signer: certificate DN: CN=Android Debug, O=Android, C=US
  ```
  Vậy APK được ký bằng đúng debug keystore CI tạo (`CN=Android Debug, O=Android, C=US`), Godot đã dùng `GODOT_ANDROID_KEYSTORE_DEBUG_*`. Lỗi chỉ là parser: `apksigner` trong build-tools 36.1.0 trên runner in cert theo scheme (`V3.0 Signer: certificate DN: ...`, có cả dòng v3.2), không in `Signer #1 certificate DN: ...`; `awk` cũ không khớp → `DN: không đọc được` → fail.
- Local không tái hiện được format `V3.0 Signer`: jar `apksigner` 36.1.0 tải từ build-tools local vẫn in `Signer #1 certificate DN:` (bản trên runner mới hơn). Vì vậy regression test dùng đúng output thật đã chụp từ CI (xem mục 4).
- Sửa (commit sau `0a3d5ac`): đọc mọi dòng có `certificate DN: ` sau chữ `Signer` (khớp `Signer #1 certificate DN: ...`, `V3.0 Signer: certificate DN: ...`, `V3.1 Signer: ...`), bỏ qua dòng bắt đầu bằng `Source Stamp` (không phải signer của APK). Vẫn yêu cầu `Verifies` + `Number of signers: 1` + mọi DN signer đều là debug (`CN=Android Debug` hoặc `CN=Godot` + `OU=Godot Engine`). Pass in DN thật; fail in tất cả DN đọc được (`A | B`) hoặc `không đọc được`.
- Mọi trường hợp FAIL: cuối log vẫn in thêm 3 block output thật (`aapt2 dump badging`, `aapt2 dump xmltree --file AndroidManifest.xml`, `apksigner verify --verbose --print-certs`).

## 4. Kiểm tra local sau khi sửa

| Kiểm tra | Cách làm | Kết quả |
|---|---|---|
| Cú pháp | `bash -n tests/verify_apk.sh tests/test_verify_apk.sh` | PASS |
| Regression test mới | `bash tests/test_verify_apk.sh` (stub aapt2/apksigner, fixture là output thật CI run #51042169606 + output thật apksigner 36.1.0 local), chạy trên Termux (Android) và trong Ubuntu 24.04 (bash 5.2 + mawk 1.3.4) | 9/9 PASS ở cả 2 môi trường: 4 ca đúng (V3.0 CI, format cũ `Signer #1`, DN Godot, bỏ qua Source Stamp), 5 ca sai (DN release, thiếu DN, 2 signer, thêm V3.1 DN release, alias `exported=false`) đều fail đúng check, exit 1, có block chẩn đoán |
| Regression test bắt đúng lỗi cũ | chạy cùng bộ test với `verify_apk.sh` của commit `0a3d5ac` | FAIL 7/9 (các ca `V3.0 Signer` không đọc được DN; ca format cũ vẫn pass) |
| 29 ca stub mở rộng (harness local, gồm 8 ca mới cho V3.0) | Ubuntu 24.04 proot | 29/29 PASS |
| Format thật (bản sửa không đổi phần launcher/badging) | Template APK Godot 4.8 thật + `aapt2` thật + `apksigner` 36.1.0 thật (format cũ `Signer #1`) + keystore kiểu CI | 11/12 ok (chỉ fail `thiếu assets/assets.sparsepck` vì template gốc không có); pass check launcher + DN `CN=Android Debug, O=Android, C=US` |
| Workflow sau khi thêm step regression | `actionlint 1.7.12 .github/workflows/android-debug.yml`; step `Regression test verify_apk.sh (không cần SDK)` nằm sau smoke test, trước export APK; chạy đúng lệnh `bash tests/test_verify_apk.sh` (đã test local 9/9, cần `zip`/`unzip`/`sha256sum`/`awk` — runner ubuntu-latest có sẵn) | PASS |

## 5. Lỗi / giới hạn còn lại

- Chưa có run CI xanh + artifact: cần Leader review, push commit mới và rerun CI. Kỳ vọng run tới: 12/12 ok, có dòng `ok ký bằng debug keystore (DN: CN=Android Debug, O=Android, C=US)`, artifact `tap-vao-le-debug-apk` được upload.
- Format `V3.0 Signer` mới chỉ thấy trên runner CI; local chỉ tái hiện bằng fixture output thật trong `tests/fixtures/`. Nếu runner đổi format nữa, block chẩn đoán sẽ in nguyên output apksigner để sửa.
- Chưa cài thử APK lên máy thật (chưa có artifact do verify fail); làm sau khi CI xanh.
- `#24` chưa đóng: cần run CI xanh + artifact `tap-vao-le-debug-apk` tồn tại.
- Đề xuất: sau mốc 1 thêm cache/secret ký release, test cài đặt APK trên máy thật; giữ workflow này làm cổng kiểm tra cho các mốc sau.

## 6. M1-04 follow-up — Landscape orientation

- Thêm smoke assertion cho `display/window/handheld/orientation = 0` (landscape) trong `tests/smoke_test.gd`.
- `tests/verify_apk.sh` kiểm tra `android:screenOrientation=0` trong manifest APK, ngoài launcher/package/signature hiện có.
- `tests/test_verify_apk.sh` thêm regression: biến thể landscape pass và manifest portrait thật từ fixture cũ fail; alias `exported=false` vẫn được kiểm riêng trên fixture landscape.
- Kiểm tra local: `bash -n tests/verify_apk.sh tests/test_verify_apk.sh` pass; regression test 10/10 pass.
- CI run #51074363514 trên commit `d6fa985` đã PASS: headless smoke test 17 checks, regression validator 10/10, APK thật pass 13 kiểm tra gồm `android:screenOrientation=0`; artifact `tap-vao-le-debug-apk` ID `17553896103`.
