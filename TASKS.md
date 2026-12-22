# TASKS — Tấp Vào Lề!

Người dùng đã yêu cầu tiếp tục hoàn thiện toàn bộ game, không dừng xin duyệt sau mỗi mốc. Leader tiếp tục báo tiến độ ngắn và chỉ chốt khi có kết quả kiểm được.

## Mốc 1: project nền, APK debug và landscape
| ID | Người nhận | Việc | File sở hữu | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|
| M1-01 | Agent_leader | Project Godot 4.8 và export preset Android. | `project.godot`, `scenes/`, `export_presets.cfg` | GAME_SPEC, INTERFACES | Hoàn tất; CI xanh |
| M1-02 | agent_E | Workflow, headless smoke test, APK validation và artifact. | `.github/workflows/`, `tests/` | M1-01 | Hoàn tất; CI/APK xanh |
| M1-03 | Agent_leader | Sửa Android orientation sang landscape. | `project.godot` | M1-01 | Hoàn tất; CI #51050610529 xanh |
| M1-04 | Agent_leader | Assert landscape trong smoke test/APK; regression portrait phải fail. | `tests/` | M1-03 | Hoàn tất; #51074363514 xanh, smoke 17, regression 10/10, APK 13/13 |

## Mốc 2: chạy xe trên đường vô tận
| ID | Người nhận | Việc | File sở hữu | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|
| M2-01 | agentA | Xe tự tăng tốc, lái analog, phanh/drift, wheelie, lean, chase camera. | `player/`, `config/game_tuning.gd` | Contract M2 | Hoàn tất; merge + CI #51073303906 xanh |
| M2-02 | AgentB | Đường đêm vô tận, pooling, làn/vạch và cây/đèn nền. | `world/` | Contract M2 | Hoàn tất; fix kiểu `382b8f1`; CI tích hợp xanh |
| M2-03 | AgentC | Xe low-poly và kit cảnh đêm/đường; ghi nguồn asset. | `assets/` | Contract M2 | Hoàn tất; merge + CI xanh |
| M2-04 | AgentD | Joystick cảm ứng landscape, phanh/wheelie và pause. | `ui/drive_controls.*` | Contract M2 | Hoàn tất; merge + CI xanh |
| M2-05 | agentA | Headless kiểm scene/API, pause, seed và road loop 100 km. | `.github/`, `tests/` | M2-01…M2-04, M2-06 | Hoàn tất; tích hợp 43/43, CI #51085912983 xanh |
| M2-06 | Agent_leader | Ghép world/player/assets/controls; nối input, tốc độ, pause/resume. | `core/`, `scenes/` | M2-01…M2-04 | Hoàn tất trên `main` `e892f25`; CI main #51086306099 xanh; artifact 17557837819 |

## Mốc 3: chướng ngại, truy đuổi và kết thúc lượt
| Mốc | Việc | Người phụ trách | Trạng thái |
|---|---|---|---|
| M3-01 · #35 | Chướng ngại 3 làn, cảnh báo, spawn công bằng, né sát nút và tín hiệu va chạm | AgentC | Đang làm song song |
| M3-02 · #34 | CSGT áp sát theo va chạm/chạy sạch, trạng thái crash, điểm và kết thúc lượt | agentA | Đang làm song song |
| M3-03 · #33 | HUD tốc độ/điểm/khoảng cách CSGT, game-over, chơi lại và về menu | AgentD | Đang làm song song |
| M3-04 | Tích hợp API, test full-run và APK debug | Agent_leader + agentA | Sau M3-01…M3-03 |

## Backlog sau Mốc 3
| Mốc | Việc | Người phụ trách | Trạng thái |
|---|---|---|---|
| 4 | Xe tải buff Nitro/Nón vàng/Hút tiền và tính điểm | AgentC + agentA | Chưa giao |
| 5 | Menu, gara, cài đặt, lưu kỷ lục, âm thanh và đồ họa hoàn chỉnh | AgentD + AgentC | Chưa giao |
| 6 | Kiểm tiêu chí, tối ưu FPS, cân bằng độ khó, APK cuối | Agent_leader + agentA + AgentC + AgentD | Chưa giao |

## Báo cáo và review
Mỗi việc một branch. Báo cáo gồm file, test/kết quả và giới hạn. Leader review, chạy CI và merge. Giao các việc độc lập song song; nếu agent hết quota thì chuyển việc cho agent còn hoạt động. Mention theo đúng `rules.md`.
