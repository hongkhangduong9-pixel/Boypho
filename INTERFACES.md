# INTERFACES — Tấp Vào Lề!

## Scene khởi động và layout
- Main scene: `res://scenes/main.tscn`, root `GameRoot` (`Node3D`).
- Mọi module được gắn từ `GameRoot`; scene module đặt trong thư mục sở hữu của agent.
- Leader sở hữu file tích hợp ở root: `project.godot`, `scenes/`, `config/`, `CREDITS.md`. Leader không nhận phần code tính năng của module.

## Sở hữu thư mục
- agent_A: `player/` — điều khiển xe và camera.
- Agent_B: `world/`, `gameplay/` — đường/chướng ngại, CSGT, va chạm, buff và điểm.
- Agent_C: `assets/` — model, vật liệu, âm thanh và ánh sáng.
- Agent_D: `ui/` — menu, HUD, joystick và cài đặt.
- agent_E: `.github/`, `tests/` — CI, export Android và kiểm tra tự động.
- Agent chỉ sửa file trong thư mục mình sở hữu; thay đổi giao diện chung phải báo Leader trước.

## Giao diện module (contract dự kiến)
- `player/player_controller.tscn`: root `PlayerController` (`CharacterBody3D`). Hàm `set_steering(value: float)`, `set_action_axis(value: float)`, `reset_run()`. Signal `crashed(severity: int, flight_distance_m: float)`. Properties `speed_kmh: float`, `distance_m: float`.
- `world/world_manager.tscn`: root `WorldManager` (`Node3D`). Hàm `reset_world()`, `advance_world(distance_m: float, speed_kmh: float)`. Signals `coin_collected(amount: int)`, `near_miss(points: int)`, `obstacle_hit(severity: int)`.
- `gameplay/pursuit_controller.tscn`: root `PursuitController` (`Node`). Hàm `reset_run()`, `report_hit(severity: int)`, `report_clean_time(seconds: float)`. Signal `caught`.
- `gameplay/run_score.gd`: `start_run()`, `add_distance(meters: float)`, `add_coins(amount: int)`, `add_near_miss(points: int)`, `add_flight_distance(meters: float)`, `finish_run()`.
- `ui/hud.tscn`: root `HUD` (`CanvasLayer`). Signals `steer_changed(value: float)`, `action_changed(value: float)`, `pause_requested`. Hàm `set_speed(value: float)`, `set_pursuit_distance(value: float)`, `show_game_over(score: int, record: int)`.
- `ui/main_menu.tscn`: root `MainMenu` (`Control`). Signals `play_requested`, `garage_requested`, `settings_requested`, `records_requested`.
- `assets/` provides scenes and resources; scripts depend on scene paths only through exported NodePaths or the above contracts.

## Mốc 1 acceptance interface
- `project.godot` points at `res://scenes/main.tscn`.
- Main scene loads as a minimal 3D scene on Godot 4.8 stable.
- Android debug export preset and workflow agree on the artifact path/name.
