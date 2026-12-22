# INTERFACES — Tấp Vào Lề!

## Scene khởi động và layout
- Main scene: `res://scenes/main.tscn`, root `GameRoot` (`Node3D`).
- `GameRoot` gắn module scenes và nối signal/input. Module không sửa scene chính hoặc project settings.
- Leader sở hữu `project.godot`, `scenes/`, `core/`, `CREDITS.md` và tích hợp module.

## Sở hữu thư mục
- agentA: `player/`, `config/game_tuning.gd`, `gameplay/` — xe, truy đuổi, va chạm, điểm.
- AgentB: `world/`, `gameplay/` — thế giới và gameplay (hiện hết quota; không giao việc mới đến khi sẵn sàng).
- AgentC: `assets/`, `world/` — art kit và hệ thống chướng ngại.
- AgentD: `ui/` — touch controls, HUD, menu, cài đặt.
- agent_E: `.github/`, `tests/` — CI, export Android, QA (đang hết quota; QA M2 đã được agentA tiếp quản).
- Chỉ sửa file trong thư mục sở hữu. Muốn đổi contract thì báo Leader trước; Leader sửa file chung và báo cả đội.

## Contract chung cho Mốc 2
- Quy ước không gian: 1 unit = 1 m; X là trái/phải, Y là lên, xe nhìn về -Z. Xe giữ quanh Z=0, thế giới trượt về +Z; đường nằm từ xe kéo dài về -Z. Tâm làn ở X = -3, 0, +3 m; mặt đường rộng 10 m. Tốc độ công khai dùng km/h; khi tính quãng đường/di chuyển dùng `speed_kmh / 3.6` m/s.
- `player/player_controller.tscn`: root `PlayerController` (`CharacterBody3D`), xe bắt đầu ở (0, 0, 0). Public API: `set_steering(value: float)` (-1 trái, +1 phải), `set_action_axis(value: float)` (-1 phanh/drift, 0 thả, +1 bốc đầu), `reset_run()`. Properties: `speed_kmh: float`, `distance_m: float`. Signal: `state_changed(speed_kmh: float, distance_m: float)`.
- `world/world_manager.tscn`: root `WorldManager` (`Node3D`). Public API: `reset_world(seed: int = -1)`, `advance_world(delta: float, speed_kmh: float)`. Signals dự trữ cho các mốc sau: `coin_collected(amount: int)`, `near_miss(points: int)`, `obstacle_hit(severity: int)`.
- `assets/motorcycle/motorcycle.tscn`: root `MotorcycleVisual` (`Node3D`), gốc đặt trên mặt đường, nhìn về -Z; dùng làm visual con của player, không chứa gameplay input.
- `ui/drive_controls.tscn`: root `DriveControls` (`CanvasLayer`). Joystick trái/phải phát `steer_changed` (-1 trái, +1 phải); joystick hành động kéo xuống/lên phát `action_changed` (-1 phanh/drift, +1 bốc đầu); cả hai nằm trong `[-1, 1]`. Có `pause_requested`. Hàm: `set_controls_enabled(enabled: bool)`, `set_speed(value: float)`.
- `core/game_root.gd` nối `DriveControls` → `PlayerController`, cập nhật `WorldManager` theo tốc độ và chuyển trạng thái tới HUD. Các module không đọc node của nhau bằng đường dẫn cứng.
- Tuning chung đọc từ `config/game_tuning.gd`: tốc độ đầu/cuối, gia tốc, nhạy lái, kích thước làn/đoạn đường, FOV và độ nghiêng. Mốc 2 chưa bật chướng ngại.

## Contract các mốc sau
- `world/world_manager.tscn`: thêm `enable_hazards(enabled: bool)` và `set_player_x(value: float)`; không đọc PlayerController trực tiếp. `obstacle_hit(severity: int)` dùng 1 cho va nhẹ, 2 cho va nặng; `near_miss(points: int)` chỉ phát khi chướng ngại vượt qua sát người chơi. Cảnh báo tối thiểu 1 giây ở tốc độ tối đa; mỗi hàng spawn luôn còn ít nhất một làn thoát.
- `gameplay/pursuit_controller.tscn`: root `PursuitController` (`Node`). Hàm `reset_run()`, `report_hit(severity: int)`, `report_clean_time(seconds: float)`; signals `distance_changed(normalized_gap: float)` trong [0,1], `caught` (CSGT bắt kịp) và `hard_crash` (va nặng). Va nhẹ làm CSGT áp sát, chạy sạch giúp tăng khoảng cách, chạm 0 thì caught.
- `gameplay/run_score.gd`: root `RunScore` (`Node`); hàm `start_run()`, `add_distance(meters: float)`, `add_coins(amount: int)`, `add_near_miss(points: int)`, `add_flight_distance(meters: float)`, `finish_run() -> int`; signal `score_changed(score: int)`.
- `ui/hud.tscn`: root `HUD` (`CanvasLayer`). Signals `pause_requested`, `restart_requested`. Hàm `set_speed(value: float)`, `set_pursuit_distance(value: float)` (normalized 0..1), `set_score(value: int)`, `show_game_over(score: int, record: int, reason: String)`.
- Restart về cùng một run scene dưới 2 giây: reset player/world/pursuit/score và ẩn game-over overlay; không reload project hoặc đổi scene để tránh mất input state.
- `core/game_root.gd` nối `PlayerController.state_changed` tới `WorldManager.set_player_x`, điểm quãng đường, tốc độ HUD; nối va chạm/né sát từ WorldManager tới PursuitController/RunScore; khi `caught` hoặc `hard_crash`, dừng điều khiển và gọi HUD game-over.
- `ui/main_menu.tscn`: root `MainMenu` (`Control`). Signals: `play_requested`, `garage_requested`, `settings_requested`, `records_requested`.

## Contract Mốc 4 — truck ride và buff
- `assets/vehicles/truck.tscn`: root `TruckVisual` (`Node3D`), origin tại mặt đường, hướng -Z; truck low-poly có thùng phẳng, dốc sau và marker cho đoạn tiếp cận/thùng/dốc xuống. Không chứa luật gameplay hoặc đèn động.
- `gameplay/truck_buff_controller.gd`: root `TruckBuffController` (`Node`). API: `reset_run()`, `begin_truck_ride()`, `update_truck_ride(delta: float, aligned: bool)`, `end_truck_ride(distance_m: float = 0.0)`, `tick(delta: float)`, `get_active_buff_id() -> StringName`, `get_buff_remaining_s() -> float`, `is_nitro_active() -> bool`, `is_magnet_active() -> bool`, `try_block_hit() -> bool`. Signals: `ride_progress_changed(progress: float)` chuẩn hóa [0,1], `buff_changed(buff_id: StringName, remaining_s: float)`, `buff_expired(buff_id: StringName)`, `flight_started`, `flight_finished(distance_m: float)`. GameRoot truyền quãng bay lúc xe hạ cánh/rời truck ride; controller phát lại quãng đường để cộng điểm.
- Bám thùng thẳng 3 giây mới trao một buff ngẫu nhiên và bắt đầu cú bay; lệch lái trước đó kết thúc ride mà không gây game-over. Nitro kéo dài 5 giây và chặn va chạm; Nón vàng chặn đúng một hit; Hút tiền tồn tại 8 giây. Khi buff hết hoặc reset phải phát trạng thái rỗng/0 để HUD xóa indicator.
- `ui/hud.tscn`: bổ sung `set_buff(buff_id: StringName, remaining_s: float)` và `set_ride_progress(progress: float)`; chỉ vẽ trạng thái, không tự quyết định gameplay.
- `core/game_root.gd` sở hữu điều phối: bắt đầu ride khi xe vào vùng thùng, cập nhật độ thẳng từ trục lái, giảm tốc tương đối trong lúc ride, gọi buff mỗi frame, áp dụng bảo vệ vào hit/hard crash, cộng flight distance vào RunScore và cập nhật HUD.
- `world/world_manager.tscn`: bổ sung `enable_coins(enabled: bool)` và `set_magnet_active(active: bool)`. Coin dùng pool cố định, không có đèn động; va trực tiếp trong cùng làn phát `coin_collected(1)`, Hút tiền tự kéo coin trong bán kính dọc tối thiểu 14 m qua cả 3 làn. GameRoot truyền trạng thái magnet mỗi frame và cộng signal coin vào RunScore.

## Contract Mốc 5 — profile và UI ngoài trận
- `gameplay/player_profile.gd`: root `PlayerProfile` (`Node`), lưu `user://player_profile.cfg`. API: `get_wallet_balance() -> int`, `add_coins(amount: int)`, `purchase_item(category: StringName, item_id: StringName, price: int) -> bool`, `owns_item(category: StringName, item_id: StringName) -> bool`, `select_item(category: StringName, item_id: StringName) -> bool`, `get_profile_snapshot() -> Dictionary`, `get_setting(key: StringName, default_value: Variant = null) -> Variant`, `set_setting(key: StringName, value: Variant)`. Signal `profile_changed(snapshot: Dictionary)`; snapshot có wallet, xe/nón đã mua và đang chọn, settings. Mặc định mở khóa một xe và một nón.
- `ui/main_menu.tscn`: root `MainMenu` (`Control`), signals `play_requested`, `garage_requested`, `settings_requested`, `records_requested`; public setters hiển thị wallet và high score. Không tự lưu profile.
- `ui/garage.tscn`: root `Garage` (`Control`), signals `back_requested`, `purchase_requested(category: StringName, item_id: StringName, price: int)`, `select_requested(category: StringName, item_id: StringName)`; nhận catalog/profile qua setter, không tự quyết định số dư.
- `ui/settings.tscn`: root `Settings` (`Control`), signals `back_requested`, `setting_changed(key: StringName, value: Variant)`; nhận và vẽ cấu hình qua setter.
- `ui/records.tscn`: root `Records` (`Control`), signal `back_requested`, hiển thị high score được truyền vào.

## Contract Mốc 6 — gamefeel polish theo playtest
- `config/game_tuning.gd` giữ toàn bộ speed/steering/camera values. Tốc độ nền 50 km/h; giữ action axis bốc đầu mới gia tốc lên tối đa 200 km/h. Nhả bốc đầu thì xe thôi tăng tốc; brake vẫn giảm tốc. Steering phản hồi nhanh hơn ở tốc độ thấp và khó kiểm soát hơn ở tốc độ cao. Camera gần người chơi ở tốc độ thấp, lùi xa mượt theo tốc độ cao.
- `assets/vehicles/police_chase_visual.tscn`: root `PoliceChaseVisual` (`Node3D`), asset low-poly gốc tự dựng, hướng -Z, không logo/phù hiệu thật và không `Light3D`. GameRoot đặt CSGT phía sau người chơi nhưng trong chase camera; khoảng cách thu hẹp theo `PursuitController.normalized_gap`.
- `ui/hud.tscn`: gió/vệt tốc độ tiết chế, intensity tăng theo speed, giảm/tắt ở speed thấp; không chặn vùng chạm joystick hoặc nội dung score.
- `world/world_manager.tscn`: street lamps emissive/additive ở hai bên đường, tránh light động; hazard warning nhỏ gọn hơn, semi-transparent và pulse/move nhẹ, vẫn nhìn rõ trước ít nhất 1 giây.

## Mốc 1 acceptance interface
- `project.godot` points at `res://scenes/main.tscn` and sets `display/window/handheld/orientation=0` (landscape).
- Main scene loads as a minimal 3D scene on Godot 4.8 stable.
- Android debug export preset and workflow agree on artifact path/name; CI checks scene, landscape manifest, package, ABI and debug signature.


## Contract Mốc 7 — stunt ramps, delayed chase và polish
- `world/world_manager.gd` phát `ramp_launched(ramp_kind: StringName, airtime_s: float, landing_clearance_m: float)` đúng một lần khi người chơi chạm dốc đúng làn. Dùng `&"flip"` cho dốc thấp và `&"airtime"` cho dốc cao. World giữ vùng đáp sạch ít nhất bằng `landing_clearance_m`; không spawn hazard trong vùng này. Coins vẫn dùng pool nhưng chỉ spawn thưa (một nhóm tối đa 2 coin mỗi khoảng 150–180 m), giữ magnet hoạt động.
- Coin pickup chỉ cộng điểm run, không cộng ví ngay. Khi kết thúc run, `core/game_root.gd` cộng `floor(final_score / 100)` coin vào `PlayerProfile` đúng một lần. Không cộng payout khi restart/menu hoặc gọi finish lặp.
- `player/player_controller.gd` thêm `start_ramp_flight(ramp_kind: StringName, airtime_s: float)`, `airborne: bool`, signal `stunt_state_changed(airborne: bool, flight_progress: float, backflip_progress: float)` và signal `stunt_landed(flight_distance_m: float, trick_points: int)`. Giữ nguyên API lái hiện có. Khi đang bay, giữ action axis dương để xoay backflip; chỉ cộng điểm vòng quay hoàn chỉnh sau khi tiếp đất.
- Bốc đầu phải rõ: `WHEELIE_PITCH_DEGREES` tối thiểu 25° (mục tiêu 28°), bánh trước nhìn thấy rời mặt đường khi giữ action axis dương. MotorcycleVisual nhận `set_wheelie_pose(wheelie_amount: float)` để rider ngả theo xe.
- `core/game_root.gd` nối event dốc với PlayerController, RunScore và HUD. Khi bay, vào slow-motion (giữ thời gian vừa đủ cho pose), zoom camera gần; khi hạ cánh, game-over, pause hay restart phải khôi phục time scale và camera. `RunScore.add_stunt_points(points: int)` cộng điểm trick.
- Khi `caught` hoặc `hard_crash`, GameRoot khóa input và bắt đầu death sequence nhưng chưa hiện game-over. PlayerController phát `crash_sequence_finished` sau khi cả bike và rider đã chạm đất; chỉ lúc đó mới finish score và hiện game-over. Restart reset tất cả visual transforms, time scale và cờ ending.
- Police chase visual đi sau với độ trễ có chủ đích cho cả lái ngang và tốc độ; không khóa cứng vào vị trí/tốc độ người chơi. Giữ CSGT trong frustum và không che xe. Nâng camera player từ tuning hiện tại một ít (khoảng +0.3 m), giữ đường/obstacle trong tầm nhìn.
- `assets/motorcycle/motorcycle_visual.gd` có hook `set_stunt_pose(airborne: bool, backflip_progress: float, style_amount: float)` và `set_wheelie_pose(wheelie_amount: float)`; `ui/hud.gd` có `set_stunt_state(airborne: bool, flight_progress: float, backflip_progress: float, trick_points: int)` và `set_run_reward_coins(amount: int)`. `MotorcycleVisual.play_crash_animation()` tách rider khỏi xe, làm cả hai văng/xoay rồi emit `crash_animation_finished` khi đã chạm đất; `PlayerController.start_crash_sequence()` relay thành `crash_sequence_finished`. Các hook chỉ trình bày trạng thái, gameplay vẫn thuộc PlayerController/GameRoot.
- Toàn bộ bổ sung giữ object pooling, không thêm Light3D động, chạy được trên Android tầm trung.
