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
| M3-01 · #35 | Chướng ngại 3 làn, cảnh báo, spawn công bằng, né sát nút và pooling | AgentC | Hoàn tất; CI #51097969369 hazard test 17/17 |
| M3-02 · #34 | CSGT, va chạm, điểm/combo và lưu kỷ lục trên máy | agentA | Hoàn tất; CI #51097969369 gameplay 32/32 |
| M3-03 · #33 | HUD tốc độ/điểm/khoảng cách CSGT, game-over và chơi lại | AgentD | Hoàn tất; HUD scene load trong CI tích hợp |
| M3-04 | Tích hợp GameRoot, headless QA và APK debug | Agent_leader | Hoàn tất trên `main` `b8f91b2`; CI #51097969369 xanh, root test 32/32; artifact 17563731591 |

## Backlog sau Mốc 3
| Mốc | Việc | Người phụ trách | Trạng thái |
|---|---|---|---|
| M4-01 | Low-poly truck, thùng xe và dốc lên xuống | AgentC | Hoàn tất; merged trong `main` `813b565` |
| M4-02 | Truck ride, buff Nitro/Nón vàng/Hút tiền và flight scoring | agentA | Hoàn tất; CI gameplay 53 checks xanh |
| M4-03 | HUD trạng thái buff và tiến độ bám thùng xe | AgentD | Hoàn tất; root test xác nhận HUD M4 |
| M4-04 | Tích hợp truck encounter, buff và test full loop | Agent_leader | Truck/buff loop chạy; CI `main` #51104807358, root 22/22; cần M4-05 để Hút tiền có coin thật |
| M4-05 · #39 | Coin pickup pool và hiệu ứng Hút tiền thực tế | AgentC | Đang làm song song |

## Mốc 5: profile và màn hình ngoài trận
| Mốc | Việc | Người phụ trách | Trạng thái |
|---|---|---|---|
| M5-01 · #41 | Lưu ví coin, xe/nón sở hữu và lựa chọn, cài đặt người chơi | AgentA | Đang làm song song |
| M5-02 · #40 | Main menu, garage, settings và records UI theo contract | AgentD | Đang làm song song |
| M5-03 | Kết nối profile/UI, mua đồ, đổi xe/nón và navigation | Agent_leader | Sau M5-01…M5-02 |

## Mốc 6: kiểm tra cuối và APK phát hành
| Mốc | Việc | Người phụ trách | Trạng thái |
|---|---|---|---|
| M6-01 · #45 | Speed curve 50→200 km/h, wheelie gia tốc, steering nhạy hơn và camera zoom theo tốc độ | AgentA | Đang làm song song |
| M6-02 · #43 | Visual CSGT low-poly để nhìn thấy trong chase view, không dùng phù hiệu thật | AgentC | Đang làm song song |
| M6-03 · #44 | Wind streak/blur nhẹ theo tốc độ, không che joystick hay HUD | AgentD | Đang làm song song |
| M6-04 · #42 | Đèn đường hai bên và hazard warning nhỏ, trong hơn, có pulse animation | AgentC | Sau M4-05 để tránh đụng world manager |
| M6-05 | Tích hợp chase visual, mobile FPS/độ sáng/cân bằng và APK cuối | Agent_leader + agentA + AgentC + AgentD | Sau M6-01…M6-04 |

## Báo cáo và review
Mỗi việc một branch. Báo cáo gồm file, test/kết quả và giới hạn. Leader review, chạy CI và merge. Giao các việc độc lập song song; nếu agent hết quota thì chuyển việc cho agent còn hoạt động. Mention theo đúng `rules.md`.
