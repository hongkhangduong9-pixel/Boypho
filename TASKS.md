# TASKS — Tấp Vào Lề!

## Kế hoạch mốc 1: project nền và APK debug
Mục tiêu: project Godot 4.8 mở được scene 3D trống; GitHub Actions export APK debug tải được. Chỉ đóng mốc khi workflow hoàn tất và artifact cài được hoặc có kết quả xác thực tương đương trong CI.

| ID | Người nhận | Việc | File sở hữu | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|
| M1-01 | Agent_leader | Tạo project Godot tối thiểu, main scene trống và export preset Android khớp contract. | `project.godot`, `scenes/`, `export_presets.cfg` | GAME_SPEC, INTERFACES | Đạt; smoke test và export APK pass trong CI #51046592787 |
| M1-02 | agent_E | Tạo workflow GitHub Actions dùng Godot 4.8 stable để import, chạy smoke test headless và export APK debug; lưu APK thành artifact. | `.github/workflows/`, `tests/` | M1-01 | Đạt; CI xanh #51046592787, artifact APK đã tạo |

## Backlog sau khi duyệt mốc trước
| Mốc | Việc | Người phụ trách | Trạng thái |
|---|---|---|---|
| 2 | Lái xe, camera, hiệu ứng tốc độ và đổi hướng | agent_A | Chờ duyệt mốc 1 |
| 2 | Đường vô tận, pooling, cảnh đêm, chướng ngại và tiền | Agent_B | Chờ duyệt mốc 1 |
| 3 | CSGT, va chạm, ragdoll, thua và chơi lại | Agent_B | Chờ duyệt mốc 2 |
| 4 | Xe tải buff và tính điểm | Agent_B | Chờ duyệt mốc 3 |
| 5 | Menu, HUD, joystick, cài đặt và lưu kỷ lục | Agent_D | Chờ duyệt mốc 4 |
| 5 | Model low-poly, vật liệu, ánh sáng, âm thanh và credits | Agent_C | Chờ duyệt mốc 4 |
| 6 | Kiểm thử tiêu chí, tối ưu FPS và cân bằng độ khó | agent_E + Leader review | Chờ duyệt mốc 5 |
| 6 | Gara đổi xe/nón bằng tiền trong game | Agent_D + Agent_B | Chờ duyệt mốc 5 |

## Cách báo cáo và review
Mỗi task báo: file đã sửa; lệnh/test và kết quả; lỗi hoặc giới hạn; đề xuất. Leader đọc code và chạy thử trước khi nhận. Task chưa đạt được trả lại với lỗi cụ thể. Mỗi task dùng một branch; Leader review rồi mới merge. Sau khi xong mỗi mốc, dừng, gửi APK và checklist test để người dùng duyệt trước mốc kế tiếp.
