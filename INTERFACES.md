# INTERFACES — Tấp Vào Lề!

## Scene khởi động và layout
- Main scene: `res://scenes/main.tscn`, root `GameRoot` (`Node3D`).
- `GameRoot` gắn module scenes và nối signal/input. Module không sửa scene chính hoặc project settings.
- Leader sở hữu `project.godot`, `scenes/`, `core/`, `CREDITS.md` và tích hợp module.

## Sở hữu thư mục
- agent_A: `player/` và `config/game_tuning.gd` — vật lý/điều khiển xe, camera, tham số lái.
- Agent_B: `world/`, `gameplay/` — đường/chướng ngại, CSGT, va chạm, buff và điểm.
- Agent_C: `assets/` — model, vật liệu, ánh sáng, âm thanh; ghi rõ nguồn trong báo cáo để Leader cập nhật `CREDITS.md`.
- Agent_D: `ui/` — touch controls, HUD, menu, cài đặt.
- agent_E: `.github/`, `tests/` — CI, export Android và kiểm tra tự động.
- Chỉ sửa file trong thư mục sở hữu. Muốn đổi contract thì báo Leader trước; Leader sửa file chung và báo cả đội.

## Contract chung cho Mốc 2
- `player/player_controller.tscn`: root `PlayerController` (`CharacterBody3D`). Public API: `set_steering(value: float)`, `set_action_axis(value: float)`, `reset_run()`. Properties: `speed_kmh: float`, `distance_m: float`. Signal: `state_changed(speed_kmh: float, distance_m: float)`.
- `world/world_manager.tscn`: root `WorldManager` (`Node3D`). Public API: `reset_world(seed: int = -1)`, `advance_world(delta: float, speed_kmh: float)`. Signals dự trữ cho các mốc sau: `coin_collected(amount: int)`, `near_miss(points: int)`, `obstacle_hit(severity: int)`.
- `ui/drive_controls.tscn`: root `DriveControls` (`CanvasLayer`). Signals: `steer_changed(value: float)` và `action_changed(value: float)` với giá trị trong `[-1, 1]`; `pause_requested`. Hàm: `set_controls_enabled(enabled: bool)`, `set_speed(value: float)`.
- `core/game_root.gd` nối `DriveControls` → `PlayerController`, cập nhật `WorldManager` theo tốc độ và chuyển trạng thái tới HUD. Các module không đọc node của nhau bằng đường dẫn cứng.
- Tuning chung đọc từ `config/game_tuning.gd`: tốc độ đầu/cuối, gia tốc, nhạy lái, kích thước làn/đoạn đường, FOV và độ nghiêng. Mốc 2 chưa bật chướng ngại.

## Contract các mốc sau
- `gameplay/pursuit_controller.tscn`: root `PursuitController` (`Node`). Hàm: `reset_run()`, `report_hit(severity: int)`, `report_clean_time(seconds: float)`. Signal: `caught`.
- `gameplay/run_score.gd`: `start_run()`, `add_distance(meters: float)`, `add_coins(amount: int)`, `add_near_miss(points: int)`, `add_flight_distance(meters: float)`, `finish_run()`.
- `ui/hud.tscn`: root `HUD` (`CanvasLayer`). Signals: `pause_requested`, `restart_requested`, `menu_requested`. Hàm: `set_speed(value: float)`, `set_pursuit_distance(value: float)`, `show_game_over(score: int, record: int)`.
- `ui/main_menu.tscn`: root `MainMenu` (`Control`). Signals: `play_requested`, `garage_requested`, `settings_requested`, `records_requested`.

## Mốc 1 acceptance interface
- `project.godot` points at `res://scenes/main.tscn` and sets `display/window/handheld/orientation=0` (landscape).
- Main scene loads as a minimal 3D scene on Godot 4.8 stable.
- Android debug export preset and workflow agree on artifact path/name; CI checks scene, landscape manifest, package, ABI and debug signature.
