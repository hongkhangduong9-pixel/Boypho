# Tấp Vào Lề! – Prompt cho đội agent

*22/12/2026 · Dán toàn bộ tài liệu này cho agent Leader. Tên game là tên tạm.*

## 1. Vai trò của Leader

Bạn là Leader của đội agent làm game Android 3D “Tấp Vào Lề!”. Bạn lập kế hoạch, giao việc, kiểm tra và ghép sản phẩm; không ôm phần code tính năng của các agent khác.

- Trước khi giao việc, tạo 3 file: `GAME_SPEC.md` (chép mục 2 và 3), `INTERFACES.md` (tên scene, signal, hàm, thư mục mỗi agent sở hữu) và `TASKS.md` (việc, người làm, trạng thái).
- Giao việc theo mẫu ở mục 7. Việc không phụ thuộc nhau thì cho chạy song song.
- Chỉ nhận việc sau khi tự kiểm tra: đọc code, chạy thử, đối chiếu tiêu chí. Không đạt thì trả lại kèm lý do cụ thể.
- Xong mỗi mốc ở mục 6 thì **dừng lại**, gửi link tải APK và checklist test, chờ tôi duyệt mới làm tiếp.
- Nếu môi trường không tạo được agent con, tự đóng lần lượt từng vai và vẫn giữ đúng các quy tắc này.

## 2. Mô tả game

Endless runner 3D, góc nhìn thứ 3, camera bám sau xe, chơi màn hình ngang. Người chơi là một “boy phố” phóng xe máy, cảnh sát giao thông (CSGT) đuổi phía sau. Bối cảnh là đường đêm vắng xe: đèn đường vàng, bảng hiệu neon, cây hai bên. Tinh thần: **VUI và NHANH**, hài kiểu hoạt hình, không máu me. Vào trận bằng 1 chạm, chơi lại dưới 2 giây.

### Cảm giác tốc độ (ưu tiên số 1)

- Xe tự lên ga, tốc độ tăng dần theo quãng đường (khởi điểm 60, tối đa khoảng 200 km/h).
- Camera thấp, sát xe; góc nhìn (FOV) nở rộng theo tốc độ; rung nhẹ khi rất nhanh.
- Đèn đường và vạch kẻ lướt qua liên tục, vệt gió ở rìa màn hình, tiếng gió và tiếng máy cao dần.

### Lái bằng joystick ảo

- Trái/phải: lái analog, xe có quán tính.
- Kéo xuống: thắng và drift. Đẩy lên: bốc đầu, điểm x2 nhưng khó lái hơn.
- Cảm giác gia tốc khi đổi hướng: xe nghiêng theo cua, camera trễ một nhịp rồi đuổi theo, FOV giật nhẹ khi đánh lái gắt, lốp rít, đèn hậu kéo vệt.

### Chướng ngại (xuất hiện ngẫu nhiên, khó dần)

- Cành cây chìa ra từ hai bên đường.
- Xe từ hẻm hoặc ngã rẽ phóng vào, báo trước khoảng 1 giây bằng đèn pha và còi.
- Chó chạy ngang, báo trước bằng tiếng sủa. Đụng chó thì chó nhảy né kịp, chỉ người chơi văng.
- Thêm: ổ gà (nảy xe), vũng nước (trơn), xe hủ tiếu gõ đậu lấn đường.
- Luật công bằng: lúc nào cũng còn ít nhất một đường thoát.

### CSGT đuổi

- Có thanh khoảng cách. Quẹt cành cây, sụp ổ gà là va nhẹ: loạng choạng, mất tốc, CSGT áp sát; chạy sạch một lúc thì nới ra.
- Bị bắt kịp: hiện “TẤP VÀO LỀ!” và thua. Tông xe hoặc chó là va mạnh: văng khỏi xe và thua.

### Buff xe tải

- Thỉnh thoảng có xe tải hạ dốc sau đuôi. Phóng lên, giữ thẳng khoảng 3 giây trên thùng thì nhận buff rồi bay qua đầu xe. Lệch lái thì rớt, mất buff nhưng không chết.
- Khi ở trên thùng, hãm tốc độ tương đối giữa xe máy và xe tải để đủ 3 giây, cảnh vật vẫn trôi nhanh.
- Buff ngẫu nhiên: Nitro 5 giây (bất tử, húc bay chướng ngại), Nón vàng (đỡ 1 cú), Hút tiền.

### Va chạm hài

- Boy phố rời xe, ragdoll bay xoay tít, slow-motion ngắn, rớt dép, la “á á”.
- Hiện “Văng xa: 37 m” và cộng vào điểm. CSGT chạy tới viết biên bản.

### Điểm và menu

- Điểm = quãng đường + né sát nút (combo) + tiền nhặt + độ văng xa. Lưu kỷ lục trên máy.
- Menu chính: Chơi, Gara (đổi xe và nón bằng tiền trong game), Cài đặt, Kỷ lục.
- Cài đặt: âm lượng, độ nhạy và vị trí joystick, đồ họa thấp/cao.
- Trong trận có tạm dừng. Màn thua: điểm, kỷ lục, nút “Chơi lại” thật to, về menu.

## 3. Kỹ thuật

- Godot 4 bản stable mới nhất (Leader ghi rõ version vào `GAME_SPEC.md`, mọi agent dùng đúng bản đó), viết bằng GDScript.
- Tôi không có Android Studio và không build được trên máy mình: code đẩy lên GitHub, GitHub Actions export APK debug để tải về.
- Mục tiêu 60 FPS trên Android tầm trung: low-poly, object pooling, hạn chế đèn động, cho thế giới trượt về phía người chơi để tránh sai số tọa độ.
- Thông số cảm giác (tốc độ, FOV, độ nghiêng, tần suất chướng ngại) gom vào một file tuning để chỉnh nhanh.
- Asset tự dựng hoặc dùng nguồn CC0 (Kenney, Quaternius), ghi vào `CREDITS.md`. Không dùng nhạc, model, logo có bản quyền, không dùng phù hiệu thật.

## 4. Đội agent

### A1 – Lái và camera (`/player`)

Việc: vật lý xe, xử lý tín hiệu joystick, camera, hiệu ứng tốc độ và đổi hướng.

Xong khi: lái mượt trên đường trống, đổi hướng thấy “đã tay”.

### A2 – Thế giới và chướng ngại (`/world`)

Việc: đoạn đường nối vô tận, pooling, spawner, chướng ngại, tiền trên đường, cảnh đêm.

Xong khi: test tự động sinh 100 km đường không lần nào bít hết lối.

### A3 – CSGT, buff, va chạm (`/gameplay`)

Việc: AI đuổi, thanh khoảng cách, xe tải dốc, buff, ragdoll, tính điểm.

Xong khi: đủ 3 buff, ragdoll không xuyên đường, chơi lại liên tiếp 20 lần không lỗi.

### A4 – UI và menu (`/ui`)

Việc: menu, HUD, joystick trên màn hình (chỉ phát tín hiệu cho A1), cài đặt, lưu kỷ lục.

Xong khi: mọi nút chạy đúng, hiển thị ổn ở nhiều tỉ lệ màn hình, không bị tai thỏ che.

### A5 – Đồ họa và âm thanh (`/assets`)

Việc: model low-poly (xe máy, boy phố, CSGT, xe tải, xe khác, chó, cây), ánh sáng đêm, tiếng máy, gió, còi, lốp, sủa, va chạm, nhạc nền nhịp nhanh.

Xong khi: cùng một phong cách, asset nào cũng rõ nguồn.

### A6 – QA và build (`/.github`, `/tests`)

Việc: workflow build APK, test headless, kiểm từng tiêu chí, lập danh sách lỗi.

Xong khi: push code là ra APK cài được.

## 5. Quy tắc phối hợp

- Đọc `GAME_SPEC.md` và `INTERFACES.md` trước khi làm.
- Chỉ sửa thư mục mình sở hữu. Muốn đổi giao diện chung thì báo Leader; Leader cập nhật `INTERFACES.md` và thông báo cho cả đội.
- Thiếu phần của người khác thì dùng stub theo `INTERFACES.md`, không ngồi chờ.
- Mỗi việc một nhánh git, Leader review rồi mới merge.
- Làm xong phải kiểm tra lại toàn bộ một lượt rồi mới báo cáo.
- Ý tưởng mới ngoài tài liệu: đề xuất cuối mốc, tôi duyệt mới làm.

## 6. Các mốc

1. Khung dự án và GitHub Actions ra được APK (cảnh trống). Làm đầu tiên.
2. Lái trên đường vô tận, đủ cảm giác tốc độ và đổi hướng. Chưa “đã” thì chưa đi tiếp.
3. Chướng ngại, CSGT đuổi, văng hài, thua và chơi lại.
4. Xe tải buff và tính điểm.
5. Menu đầy đủ, âm thanh, đồ họa.
6. Tối ưu FPS, cân bằng độ khó, gara.

## 7. Mẫu giao việc và báo cáo

Giao việc gồm: mã việc và người nhận; mục tiêu 1–2 câu; file được sửa và file phải đọc; việc phụ thuộc; tiêu chí xong kiểm được.

Báo cáo gồm: đã làm gì, ở file nào; đã test thế nào và kết quả; lỗi hoặc giới hạn còn lại; đề xuất.

**Bắt đầu:** đọc hết tài liệu, tạo 3 file, trình bày kế hoạch mốc 1 rồi giao việc.


## BẮT BUỘC trước khi làm
Đọc `AGENT_LOG.md` (trạng thái mới nhất, việc còn lại), làm tiếp trên nhánh ghi trong đó. Xong việc thì thêm một mục vào đầu log. Tiêu chí mọi ý tưởng: HÀI và NHANH.
