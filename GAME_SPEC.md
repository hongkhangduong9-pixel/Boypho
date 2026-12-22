# GAME_SPEC — Tấp Vào Lề!

## 2. Mô tả game

Endless runner 3D, góc nhìn thứ 3, camera bám sau xe, chơi màn hình ngang. Người chơi là một “boy phố” phóng xe máy, cảnh sát giao thông (CSGT) đuổi phía sau. Bối cảnh là đường đêm vắng xe: đèn đường vàng, bảng hiệu neon, cây hai bên. Tinh thần: **VUI và NHANH**, hài kiểu hoạt hình, không máu me. Vào trận bằng 1 chạm, chơi lại dưới 2 giây.

### Cảm giác tốc độ (ưu tiên số 1)

- Xe chạy nền 50 km/h; giữ joystick hành động lên để bốc đầu và gia tốc tới tối đa 200 km/h. Thả ra thì xe giảm dần về 50 km/h.
- Lái phản hồi nhanh ở tốc độ thấp và khó kiểm soát hơn khi nhanh. Camera gần xe lúc chậm, lùi xa và mở FOV theo tốc độ; rung nhẹ khi rất nhanh.
- Đèn đường và vạch kẻ lướt qua liên tục, vệt gió ở rìa màn hình, tiếng gió và tiếng máy cao dần.

### Lái bằng joystick ảo

- Trái/phải: lái analog, xe có quán tính.
- Kéo xuống: thắng và drift. Đẩy lên: bốc đầu rõ ràng, bánh trước nhấc khỏi mặt đường; điểm x2 nhưng khó lái hơn.
- Cảm giác gia tốc khi đổi hướng: xe nghiêng theo cua, camera trễ một nhịp rồi đuổi theo, FOV giật nhẹ khi đánh lái gắt, lốp rít, đèn hậu kéo vệt.

### Chướng ngại (xuất hiện ngẫu nhiên, khó dần)

- Cành cây chìa ra từ hai bên đường.
- Xe từ hẻm hoặc ngã rẽ phóng vào, báo trước khoảng 1 giây bằng đèn pha và còi.
- Chó chạy ngang, báo trước bằng tiếng sủa. Đụng chó thì chó nhảy né kịp, chỉ người chơi văng.
- Thêm: ổ gà (nảy xe), vũng nước (trơn), xe hủ tiếu gõ đậu lấn đường.
- Luật công bằng: lúc nào cũng còn ít nhất một đường thoát.
- Làm mới chướng ngại để silhouette, màu và phản ứng khi né/va chạm đọc rõ ngay trong một nhịp nhìn; giữ low-poly gọn cho Android.

### CSGT đuổi

- Có thanh khoảng cách. Quẹt cành cây, sụp ổ gà là va nhẹ: loạng choạng, mất tốc, CSGT áp sát; chạy sạch một lúc thì nới ra.
- Bị bắt kịp: hiện “TẤP VÀO LỀ!” và thua. Tông xe hoặc chó là va mạnh: văng khỏi xe và thua.
- CSGT ở trong khung hình nhưng không dính sát xe: lệch lái và thay đổi tốc độ trễ sau người chơi một nhịp, rồi tăng/giảm tốc để bám lại. Camera nâng cao hơn hiện tại một chút.

### Buff xe tải

- Thỉnh thoảng có xe tải hạ dốc sau đuôi. Phóng lên, giữ thẳng khoảng 3 giây trên thùng thì nhận buff rồi bay qua đầu xe. Lệch lái thì rớt, mất buff nhưng không chết.
- Khi ở trên thùng, hãm tốc độ tương đối giữa xe máy và xe tải để đủ 3 giây, cảnh vật vẫn trôi nhanh.
- Buff ngẫu nhiên: Nitro 5 giây (bất tử, húc bay chướng ngại), Nón vàng (đỡ 1 cú), Hút tiền.

### Dốc biểu diễn và bay

- Rải dốc thấp để thực hiện backflip và dốc cao cho thời gian bay dài hơn; chạm dốc đúng làn mới phóng.
- Trên không, giữ joystick hành động lên để xoay backflip; lái trái/phải tạo dáng. Mỗi vòng hoàn chỉnh cộng điểm khi tiếp đất an toàn.
- Khi bay, camera tiến gần và game vào slow-motion; khi tiếp đất hoặc kết thúc run phải trả camera/tốc độ thời gian về bình thường. Không đặt chướng ngại trong vùng đáp.

### Va chạm hài

- Khi thua, cả xe lẫn boy phố văng đi và xoay kiểu hoạt hình; người lái tách khỏi xe, rớt dép, la “á á”. Chỉ hiện màn game over sau khi cả hai chạm đất; trong lúc bay có slow-motion ngắn.
- Hiện “Văng xa: 37 m” và cộng vào điểm. CSGT chạy tới viết biên bản.

### Điểm và menu

- Điểm = quãng đường + né sát nút (combo) + tiền nhặt hiếm + độ văng xa + stunt. Coin trên đường thưa, không tạo dải dày. Sau run, coin vào ví được tính bằng `floor(score / 100)`; nhặt coin giữa đường không cộng ví tức thời. Lưu kỷ lục trên máy.
- Menu chính: Chơi, Gara (đổi xe và nón bằng tiền trong game), Cài đặt, Kỷ lục.
- Cài đặt: âm lượng, độ nhạy và vị trí joystick, đồ họa thấp/cao.
- Trong trận có tạm dừng. Màn thua: điểm, kỷ lục, nút “Chơi lại” thật to, về menu.

## 3. Kỹ thuật

- Engine: Godot 4.8 stable (phát hành ngày 10/12/2026), viết bằng GDScript. Mọi agent dùng đúng bản này.
- Tôi không có Android Studio và không build được trên máy mình: code đẩy lên GitHub, GitHub Actions export APK debug để tải về.
- Mục tiêu 60 FPS trên Android tầm trung: low-poly, object pooling, hạn chế đèn động, cho thế giới trượt về phía người chơi để tránh sai số tọa độ.
- Thông số cảm giác (tốc độ, FOV, độ nghiêng, tần suất chướng ngại) gom vào một file tuning để chỉnh nhanh.
- Asset tự dựng hoặc dùng nguồn CC0 (Kenney, Quaternius), ghi vào `CREDITS.md`. Không dùng nhạc, model, logo có bản quyền, không dùng phù hiệu thật.
