# Đưa model vào game (giao cho agent)
- File .glb tạo bởi `make_models.py`; Y hướng lên, gốc ở mặt đường.
- `bike.glb` thay mesh trong `motorcycle.tscn`: tên node Chassis/RearWheel, FrontForkAssembly/FrontWheel, Rider, BodyMain, BodyWing, TailFairing, Taillight, Helmet, HelmetStripe, Visor khớp `motorcycle_visual.gd`. Giữ lại HeadlightBeam và 2 Marker3D cũ. Kiểm tra kiểu node khi import và đổi màu xe/nón.
- `police_bike.glb` thay `police_chase_visual.tscn` (giữ script, đèn nhấp nháy).
- `car`, `noodle_cart`, `dog`, `barrier`: instance vào `VisualBody` trong `hazard_visuals.gd` (thay khối cũ). Xe mặt trước +Z, chó quay +X. Giữ nguyên hitbox và WarningStrip/Beacon; rào chắn đặt ở ổ gà.

## Bản v2 (chạy `python3 models_v2.py`; cần make_models.py)
- `truck`: thay mesh trong truck.tscn, giữ script và Markers; kiểm tra tên node truck_visual.gd cần (bánh, đèn, dốc).
- `ramp_small`, `ramp_big`: thay PrismMesh và đèn trong stunt_system.gd `_make_ramp()` (không xoay thêm).
- `pothole`, `fallen_branch`: vào VisualBody; scale cho khớp hitbox cũ.
- `street_lamp`, `tree`, `shophouse`: thay khối trong world_manager.gd `_add_scenery`; dùng chung mesh/MultiMesh.
- Đo FPS trên điện thoại: car ~45k và truck ~50k tam giác; cần thì giảm phân đoạn hoặc bật LOD.
