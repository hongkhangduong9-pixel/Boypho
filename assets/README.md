# Assets — Art Kit (Tấp Vào Lề!)

Bộ asset low-poly cho đường đêm Việt Nam, tối ưu cho **Godot 4.8 GL Compatibility** (mục tiêu 60 FPS Android tầm trung).

## Nguồn gốc asset (để Leader cập nhật `CREDITS.md`)
- **100% tự dựng nội bộ** (original procedural/primitive low-poly scenes & materials, không dùng model/texture/nhạc/logo/phù hiệu bên ngoài có bản quyền).

## Danh mục file

### 1. Xe máy & người lái (`assets/motorcycle/`)
- `motorcycle.tscn` — Root `MotorcycleVisual` (`Node3D`), gốc tại `(0, 0, 0)` trên mặt đường, hướng nhìn **`-Z`**.
  - Bánh trước tâm `(0, 0.29, -0.68)` bán kính `0.29 m` → chạm đất đúng `y = 0.000 m`.
  - Bánh sau tâm `(0, 0.30, +0.66)` bán kính `0.30 m` → chạm đất đúng `y = 0.000 m`.
  - Chi tiết: fairing đỏ cam, động cơ/crank cover, pô chéo mạ chrome, phanh đĩa, tay lái + gương, đèn pha + chùm sáng cộng (additive, không tốn đèn động), đèn hậu đỏ sáng rõ cho góc chase camera + 2 xi-nhan vàng, biển số trống.
  - Người lái "boy phố": áo khoác teal có sọc trắng dễ nhận diện từ phía sau, quần jeans tối, mũ bảo hiểm vàng + kính tối, đôi dép vàng.
  - Anchor `Marker3D`: `TaillightAnchor`, `RearWheelAnchor`, `FrontWheelAnchor`.
- `motorcycle_visual.gd` — Hook hình ảnh thuần túy (không chứa gameplay input/physics):
  - `spin_wheels(distance_delta_m: float)`
  - `set_steering_visual(steer: float)`
  - `set_braking(active: bool)`
  - `set_headlight_enabled(enabled: bool)`

### 2. Xe tải thùng phẳng & dốc sau (`assets/vehicles/` — M4-01)
- `truck.tscn` — Root `TruckVisual` (`Node3D`), gốc tại `(0, 0, 0)` trên mặt đường, hướng nhìn **`-Z`**.
  - 6 bánh (2 trước, 4 sau tandem) bán kính `0.52 m`, tâm `y = 0.52 m` → chạm đất đúng `y = 0.000 m`.
  - Cabin vàng cam nổi bật ban đêm, đèn pha emissive + 2 chùm sáng additive (**0 `Light3D`**), đèn hậu đỏ dưới thùng, beacon vàng trên nóc.
  - Thùng phẳng dài `9.0 m` (`Z ∈ [-3.5, +5.5]`), rộng `2.5 m`, mặt trên đúng `y = 1.200 m`, có gờ dẫn hướng phát sáng cyan hai bên.
  - Dốc sau nối khít từ `(0, 0.0, +10.5)` lên `(0, 1.2, +5.5)` (dài `5.142 m`, góc `13.5°`) với 3 thanh mũi tên chevron vàng phát sáng.
  - Mép phóng phía trước `FrontLaunchLip` từ `(0, 1.2, -3.5)` lên `(0, 1.55, -4.7)`.
  - Markers (`Markers/`): `ApproachMarker`, `RampStartMarker`, `DeckStartMarker`, `DeckCenterMarker`, `DeckEndMarker`, `ExitRampMarker`, `LandingZoneMarker`.
- `truck_visual.gd` — Hook thuần hình ảnh (không chứa gameplay/input):
  - `spin_wheels(distance_delta_m: float)`
  - `set_beacon_active(active: bool)`
  - `set_ramp_pulse(time_s: float)`

### 3. Kit cảnh đêm & đường (`assets/scenery/`)
- `street_lamp.tscn` — Root `StreetLamp` (`Node3D`), gốc `y = 0`, tay đèn vươn về `+X` (đặt vỉa hè trái; xoay Y 180° cho vỉa hè phải). Dùng fixture emissive + cone ánh sáng additive (`cast_shadow = 0`) → **0 đèn động OmniLight3D**.
- `night_tree.tscn` — Root `NightTree` (`Node3D`), gốc `y = 0`, thân loe gốc + tán nhiều tầng 3 sắc xanh teal/emerald nổi bật trên nền trời đêm.
- `neon_sign.tscn` — Root `NeonSign` (`Node3D`), gốc `y = 0`, khung thép + viền/thanh neon cyan, magenta, coral trừu tượng (không chữ/logo thật).
- `road_segment_kit.tscn` — Root `RoadSegmentKit` (`Node3D`), khớp contract `INTERFACES.md`:
  - Mặt đường rộng `10.0 m` (`X ∈ [-5, +5]`), mặt trên đúng `y = 0.000 m`.
  - Chiều dài `20.0 m` (`Z ∈ [-10, +10]`).
  - 3 làn tâm `X = -3, 0, +3 m` (vạch đứt trắng tại `X = ±1.5 m`, vạch biên vàng tại `X = ±4.65 m`).
  - Vỉa hè rộng `2.4 m` mỗi bên + bó vỉa sọc đỏ/kem xen kẽ.

### 4. Vật liệu & môi trường
- `assets/materials/*.tres` — 18 `StandardMaterial3D` dùng chung (đường, vạch kẻ, vỉa hè, bó vỉa, đèn đường, cây, neon, nón sáng).
- `assets/environment/night_environment.tres` — `Environment` với `ProceduralSkyMaterial` xanh chàm đêm, `ambient_light_energy = 0.65`, `tonemap_mode = Filmic`, sương mù nhẹ tạo chiều sâu tốc độ.
