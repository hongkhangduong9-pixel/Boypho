# AGENT LOG (mới nhất ở trên)
Nhánh mới nhất: `task/M11-juice`. CHƯA lần nào chạy trong Godot (M8–M11 do Claude viết, môi trường không có Godot).
## M20 — model mới: 3 xe skin, CSGT, boy phố (Claude)
- `assets/models/riders/`: `bike_hacma` (xe số đen bạc), `bike_tiachop` (xanh), `bike_hovang` (đen vàng), `boy.glb` (KHÔNG mũ bảo hiểm), `boy_ragdoll.glb`; `assets/models/police_bike.glb` thay mới (mô tô trắng + anh CSGT). Thiết kế riêng, không dùng mẫu/logo hãng. Nguồn dựng: `riders/src/`.
- Gara: "Nón bảo hiểm" đổi thành "Kiểu tóc" (giữ id cũ, không mất đồ đã mua). Đổi xe lúc vừa ngã sẽ áp dụng khi chơi lại.
- Ngã: văng kính (thay cho mũ); ragdoll dùng thân model. CSGT chạy lệch phải (`POLICE_SIDE_M` trong `core/game_root.gd`) để không che xe.
- Đã chạy Godot 4.8 (Linux): test headless + chụp hình, cả chế độ an toàn Android. CHƯA đo FPS/chạy trên máy thật. `m7_headless_qa` lỗi parse từ trước, chưa sửa. `bike.glb` cũ không còn dùng.

## M19 — 2 sự kiện, coin mạng
- Sửa mất người lái sau khi chơi lại. Ngã tư (vuốt lên), xe tải chắn (vuốt xuống), coin +1 mạng, chó/xe/cành di chuyển, bỏ xe buff (test cũ về xe buff có thể fail). Mới kiểm tra cú pháp, CHƯA chơi thử.

## M18 — âm thanh bằng file
- `gameplay/sfx.gd` nạp 18 file `.ogg` trong `assets/audio/` (render từ code cũ), bỏ tổng hợp lúc chạy và bỏ cờ `user://audio_boot`. Đã test nạp/phát bằng Godot 4.8 headless, CHƯA thử trên Android. Lỗi văng chưa rõ nguyên nhân.

## M12 — âm thanh, vật lý khi ngã, hiệu ứng
- Đã gắn 14 model (assets/models/models.gd). Bánh xe tải không quay. Cần đo FPS.
- `gameplay/sfx.gd` mới; bỏ chữ khi né; hết đụng vật cản khi đang trên xe tải. CHƯA chạy trong Godot.


## M11 — ánh sáng, camera, cảnh ngã, trò hài
- `gameplay/juice.gd`: đèn trăng có bóng, đèn pha, đèn CSGT chớp; camera nghiêng/rung; lời thoại; 3 lần né sát = NƯỚC MÍA TURBO (+35 km/h); ngã: chậm hình, bánh xe + nón văng, CSGT tới hỏi giấy tờ, sao quay.
- Đường ướt bóng chỉnh trong `core/game_root.gd`. Chủ ý bỏ luật "zero Light3D" cũ: thêm 4 đèn, cần đo FPS.

## M10 / M9 — model và cảnh quay
- 14 model `.glb` trong `assets/models/`, CHƯA gắn vào game: làm theo `INTEGRATE.md`.
- Cảnh lộn điện ảnh trong `gameplay/stunt_system.gd`.

## M8 — lối chơi
- Camera cao hơn, CSGT bám trễ 0,45 s, bỏ xu trên đường (xu = điểm/100), dốc backflip và dốc siêu bay, ngã xong mới Game Over, bốc đầu 40°.

## Việc còn lại (theo thứ tự)
1. Mở bằng Godot 4.8, sửa hết lỗi parse/runtime, chạy thử ván: nhảy, ngã, chơi lại (kiểm tra bánh, nón, người gắn lại đúng).
2. Cập nhật test cũ (xu, Game Over hiện ngay, "zero Light3D").
3. Gắn model, đo FPS trên Android, export APK.
4. Âm thanh hài: còi CSGT, "bốp", turbo.
