# Đưa model vào game (giao cho agent)
- File .glb tạo bởi `make_models.py`; Y hướng lên, gốc ở mặt đường.
- `bike.glb` thay mesh trong `motorcycle.tscn`: tên node Chassis/RearWheel, FrontForkAssembly/FrontWheel, Rider, BodyMain, BodyWing, TailFairing, Taillight, Helmet, HelmetStripe, Visor khớp `motorcycle_visual.gd`. Giữ lại HeadlightBeam và 2 Marker3D cũ. Kiểm tra kiểu node khi import và đổi màu xe/nón.
- `police_bike.glb` thay `police_chase_visual.tscn` (giữ script, đèn nhấp nháy).
- `car`, `noodle_cart`, `dog`, `barrier`: instance vào `VisualBody` trong `hazard_visuals.gd` (thay khối cũ). Xe mặt trước +Z, chó quay +X. Giữ nguyên hitbox và WarningStrip/Beacon; rào chắn đặt ở ổ gà.
