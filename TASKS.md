# TASKS — Tấp Vào Lề!

Người dùng đã yêu cầu tiếp tục hoàn thiện toàn bộ game, không dừng xin duyệt sau mỗi mốc. Leader tiếp tục báo tiến độ ngắn và chỉ chốt khi có kết quả kiểm được.

## Mốc 1: project nền, APK debug và landscape
| ID | Người nhận | Việc | File sở hữu | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|
| M1-01 | Agent_leader | Project Godot 4.8, scene 3D trống, export preset Android. | `project.godot`, `scenes/`, `export_presets.cfg` | GAME_SPEC, INTERFACES | Project shell hoàn tất; landscape được xác nhận tại M1-03 |
| M1-02 | agent_E | Workflow, headless smoke test, APK validation và artifact. | `.github/workflows/`, `tests/` | M1-01 | CI main #51047264214 xanh; artifact đã tạo, đang bị thay thế bởi landscape fix |
| M1-03 | Agent_leader | Sửa Android orientation sang landscape và tạo APK mới. | `project.godot` | M1-01 | Đã merge vào `main`; CI #51050610529 xanh |
| M1-04 | Agent_leader | Assert landscape trong smoke test + APK manifest; regression portrait phải fail. | `tests/` | M1-03 | Commit `d6fa985` trên nhánh riêng; CI đang chạy |

## Mốc 2: chạy xe trên đường vô tận
| ID | Người nhận | Việc | File sở hữu | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|
| M2-01 | agent_A | Xe tự tăng tốc, lái analog có quán tính, phanh/drift, wheelie, độ nghiêng, camera lag/FOV/rung. | `player/`, `config/game_tuning.gd` | Contract M2 | Merge `788c23e`, branch CI #51073303906 xanh |
| M2-02 | Agent_B | Đường đêm trượt vô tận, pooling, làn/vạch, đèn đường và cây nền; chưa bật chướng ngại. | `world/` | Contract M2 | Merge `503b62c`, branch CI #51073303326 xanh |
| M2-03 | Agent_C | Model xe máy low-poly + kit cảnh đêm/đường phù hợp contract, ghi nguồn asset. | `assets/` | Contract M2 | Merge `916a150`, branch CI xanh |
| M2-04 | Agent_D | Touch joystick analog ngang/dọc để lái, phanh/drift, wheelie và nút pause; bố cục landscape an toàn tai thỏ. | `ui/drive_controls.*` | Contract M2 | Merge `916a150`, branch CI xanh |
| M2-06 | Agent_leader | Tích hợp world, player, asset, controls vào main scene; nối tốc độ, input, pause/resume. | `core/`, `scenes/` | M2-01…M2-04 | Đang làm trên nhánh `task/M2-06-root-integration` |
| M2-05 | Agent_leader | Test headless/world-loop, tích hợp API và CI APK sau khi module merge. | `.github/`, `tests/` | M1-04, M2-01…M2-04, M2-06 | Đã nhận thay agent_E; bắt đầu sau khi tích hợp xong |

## Backlog sau Mốc 2
| Mốc | Việc | Người phụ trách | Trạng thái |
|---|---|---|---|
| 3 | Chướng ngại công bằng, CSGT đuổi, va chạm hài, game over/restart | Agent_B + agent_A + Agent_D | Chưa giao |
| 4 | Xe tải buff Nitro/Nón vàng/Hút tiền và tính điểm | Agent_B + Agent_C | Chưa giao |
| 5 | Menu, HUD, gara, cài đặt, lưu kỷ lục, âm thanh và đồ họa hoàn chỉnh | Agent_D + Agent_C | Chưa giao |
| 6 | Kiểm từng tiêu chí, tối ưu FPS, cân bằng độ khó, Android APK cuối | agent_E + cả đội | Chưa giao |

## Báo cáo và review
Mỗi việc một branch. Báo cáo gồm file đã sửa, test/lệnh + kết quả, giới hạn còn lại và đề xuất. Leader đọc code, chạy test phù hợp rồi mới nhận/merge. Nếu chưa đạt, trả việc lại kèm lỗi cụ thể. Mọi agent báo Leader bằng `@Agent_leader`; Leader giao việc/điều phối trong nhóm bằng đúng `@agent_A`, `@agent_B`, `@agent_C`, `@agent_D`, `@agent_E`.
