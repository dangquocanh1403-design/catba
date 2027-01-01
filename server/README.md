# Máy chủ CAT BA LIFE RP (v108, v111 đến v114)

Ba phần tách rời: **Game** (thư mục `godot/`), **máy chủ game** (cũng mã Godot, chạy không màn hình, UDP 24600) và **Backend** (Node, HTTP 8787, cơ sở dữ liệu SQLite).

## Chạy thử trên Windows
Cần Node.js 22.13 trở lên. Mở dự án bằng Godot một lần cho nó nhập tài nguyên, rồi chạy `server\CHAY-THU-2-NGUOI.bat`.

## Chơi với bạn bè, không thuê máy chủ (Tailscale, v116)
Máy của chủ phòng làm máy chủ. Tailscale nối thẳng các máy và tự mã hóa đường truyền, không phải mở cổng ở cục phát Wi-Fi.
- Chủ phòng: cài Node.js và [Tailscale](https://tailscale.com/download), đăng nhập, chạy `server\MO-MAY-CHU.bat`. Ở trang [Machines](https://login.tailscale.com/admin/machines) bấm dấu ba chấm của máy mình, Share, chép đường dẫn mời gửi cho từng bạn.
- Bạn bè: cài Tailscale, mở đường dẫn mời, tải game (Code > Download ZIP) và Godot 4.7.2, chạy `server\VAO-CHOI.bat`, nhập địa chỉ `100.x.x.x` của chủ phòng. Không cần Node.js.
- Hai bên phải cùng phiên bản game. Mới thử trên Linux qua địa chỉ mạng, chưa thử qua Tailscale và Windows thật.

## Chạy tay (gốc repo)
```
node --no-warnings server/backend/may-chu.mjs
cp server/may-chu.mau.cfg server/may-chu.cfg
godot --headless --path godot res://scenes/server.tscn -- --config=server/may-chu.cfg
```
- Dừng an toàn: tạo tệp `server/du-lieu/dung-lai`. Tắt ngang thì mất nhiều nhất 60 giây cuối.
- Địa chỉ, cổng, số người tối đa, bảo trì: `may-chu.cfg`. Log: `server/du-lieu/game-<ngày>.log`, mỗi phút ghi số người, thời gian một nhịp, RAM, CPU.
- Game nối tới đâu: `godot/may_chu.cfg` (để trống = chơi một mình như cũ).
- Khóa giữa máy chủ game và Backend tự sinh ở `server/du-lieu/khoa-may-chu.txt`. Không đưa thư mục `du-lieu` lên GitHub.
- Biến môi trường Backend: `CATBA_DATA`, `CATBA_API_HOST`, `CATBA_API_PORT`, `CATBA_TLS_CERT`, `CATBA_TLS_KEY`, `CATBA_TRUST_PROXY=1` (sau Caddy/Nginx), `CATBA_SERVER_KEY`.
- **Mở ra Internet thì bắt buộc dùng HTTPS cho Backend**, nếu không mật khẩu đi dạng thường. Không mở cổng 8787 thẳng ra ngoài.

## Luồng vào game
Đăng nhập lấy mã phiên, `POST /v1/join` lấy vé dùng một lần (60 giây), đưa vé cho máy chủ game, máy chủ hỏi Backend để biết đó là ai. Máy khách không bao giờ tự khai Account ID.

## Admin
Chỉ admin được bay và dịch chuyển; máy chủ tự kiểm tra, kéo người thường về chỗ cũ. Cấp quyền trên máy đặt Backend: `node --no-warnings server/backend/quyen.mjs <tên tài khoản> admin` (bỏ quyền: `choi`). Game đọc `Net.me.admin`.

## Mã nguồn (`godot/scripts/net/`)
`net.gd` autoload `Net`, mọi RPC; `net_link.gd` lớp vận chuyển ENet (đổi mạng thì sửa ở đây); `proto.gd` gói tin; `server.gd` máy chủ; `client.gd`, `person.gd`, `screen.gd` phía game; `world.gd` giờ game chung bằng MultiplayerSynchronizer; `api.gd` gọi Backend.

`net_account.gd` màn hình đăng nhập hỏi Backend; `cars.gd` (máy khách) và `garage.gd` (máy chủ) đồng bộ xe.

## Đăng nhập, nhân vật (v111)
Có địa chỉ Backend thì màn hình đăng ký, đăng nhập của game dùng tài khoản trên máy chủ (khác với tài khoản lưu trên máy khi chơi một mình). Nhân vật trên máy chủ là bản chính, tải về mỗi lần đăng nhập. Chat toàn máy chủ; giọng nói chỉ tới người trong 35 m.

## Xe (v111)
Xe đậu sẵn đánh số theo `data/vehicles.json`; xe mua, thuê, lấy của NPC có mã 1000 + slot, mỗi người một chiếc. Máy chủ quyết định ai được lái, ai ngồi ghế nào, nhớ chỗ đậu và xăng; máy người lái tính vật lý. Xe bỏ không 2 phút mà không ai trong 150 m thì về chỗ gốc; máy chủ khởi động lại thì mọi xe về chỗ gốc. Xe méo, vỡ kính chưa truyền sang máy khác.

## Tiền, balo, máu, đánh nhau (v112)
Máy chủ giữ số dư, đồ trong balo, đồ bỏ dưới đất và ba chỉ số máu, ăn, uống (`ledger.gd`; phía game: `goods.gd`). Mua đồ phải đủ giá, balo chỉ được bớt đi, máu chỉ tăng theo đồ đã dùng. Giao dịch lưu xuống cơ sở dữ liệu trong 3 giây. Tiền công: máy chủ không mô phỏng công việc, chỉ chặn số tiền vô lý theo quãng đường đã đi và theo phút, nên vẫn có thể gian trong mức đó. Đánh người chơi khác: máy chủ xét khoảng cách, hướng, nhịp đánh, đỡ và né rồi mới trừ máu; gục thì tỉnh lại ở bệnh viện.

## Thuyền, xe buýt, xe NPC, người đi đường (v113)
- Máy chủ không dựng map nên không tự chạy xe NPC. Trong nhóm người đứng gần nhau (150 m), nó chọn một người "dẫn" (`stage.gd`): máy đó chạy xe NPC, xe buýt và gửi 10 lần mỗi giây, máy khác vẽ theo (`scene.gd`). Người dẫn thoát thì máy khác chạy tiếp từ đúng chỗ đó.
- Người đi bộ tính theo giờ chung của máy chủ, không tốn mạng. Ai đánh, tông người nào thì máy đó gửi người ấy.
- Giờ xe buýt theo giờ máy chủ. Khách đứng đợi ở trạm thì máy người dẫn đưa xe tới. Thuyền bến Bèo giữ như xe đậu sẵn (`boats.gd`).
- Giới hạn: lúc hai người mới tới gần nhau, xe NPC của một bên đổi sang bộ xe của bên kia nên có thể thấy xe biến mất, hiện ra một lần. Người đang ngồi xe buýt vẫn tự dẫn cho tới khi xuống. Xe NPC do máy người chơi chạy nên người sửa game có thể làm xe NPC chạy sai cho người đứng gần, không ảnh hưởng tiền, đồ.

## Thử tải (v111)
`bash godot/tests/check_load.sh "32 64 100" [--wide]`: kết nối thật, gửi 15 lần mỗi giây, không dựng map. Đo trên máy 4 nhân dùng chung cho cả máy chủ và người giả; một nhịp có 66 ms để làm xong:

| Người | Đứng ở đâu | Nhịp nặng nhất | CPU (một nhân) | Máy chủ gửi | Kết quả |
|---|---|---|---|---|---|
| 32 | cùng một chỗ | 5 ms | 5 % | 2,4 Mbit/s | tốt |
| 100 | cùng một chỗ | 23 ms | 22 % | 24 Mbit/s | tốt |
| 200 | cùng một chỗ | 91 ms | 76 % | 96 Mbit/s | đủ dữ liệu, sát giới hạn |
| 250 | cùng một chỗ | | | 103 Mbit/s | quá tải, rớt 20 người |
| 300 | rải trong bán kính 1,5 km | 109 ms | 49 % | 12 Mbit/s | chạy được, có nhịp trễ |

RAM khoảng 300 MB. Chưa đo qua Internet.

Phía máy người chơi (`godot/tests/net_crowded.gd`, đo trên map thật, không có card đồ họa): mỗi người đứng gần thêm khoảng 0,025 ms CPU mỗi khung. 32 người trước mặt: thêm 0,8 ms CPU, 203 lệnh vẽ (khoảng 10 %), 260 nghìn tam giác và 380 MB bộ nhớ hình khi ai cũng mặc khác nhau, có người xăm. FPS thật trên máy Intel UHD chưa đo.

## Cài lên VPS (v114)
Cần: Ubuntu 22.04/24.04 hoặc Debian 12, từ 1 GB RAM, một tên miền trỏ về IP của máy, mở cổng TCP 80, 443 và UDP 24600 (cả ở trang quản lý của nhà cung cấp). Không mở 8787.
```
git clone --depth 1 --filter=blob:none --sparse https://github.com/dangquocanh1403-design/catba && cd catba
git sparse-checkout set --no-cone /server/ /godot/scripts/ /godot/project.godot /godot/scenes/server.tscn /godot/data/vehicles.json /godot/characters/catalog.json
sudo bash server/trien-khai/cai-dat.sh ten-mien-cua-ban.vn
bash server/trien-khai/kiem-tra.sh ten-mien-cua-ban.vn
```
- Cài: Node, Godot, Caddy (có kiểm mã tải về), ba dịch vụ systemd tự chạy lại khi lỗi hoặc khởi động máy, HTTPS tự gia hạn, sao lưu mỗi ngày giữ 14 bản ở `/var/lib/catba/sao-luu`.
- Oracle Cloud (Ubuntu, x86 hoặc Ampere ARM): `cai-dat.sh` tự mở iptables trong máy; vẫn phải thêm Ingress Rule cho TCP 80, 443 và UDP 24600 trong Security List của mạng ở trang Oracle. Chưa chạy thử trên Oracle thật.
- Cập nhật: `git pull` rồi chạy lại `cai-dat.sh`. Người đang chơi được lưu trước khi dừng. Game và máy chủ phải cùng phiên bản.
- Cấu hình `/etc/catba/may-chu.cfg`, log `journalctl -u catba-game -f`, dừng `sudo systemctl stop catba-game`.
- Cấp admin: `cd /opt/catba && sudo -u catba CATBA_DATA=/var/lib/catba bin/node --no-warnings server/backend/quyen.mjs <tên> admin`.
- Trong game đặt `url="https://ten-mien-cua-ban.vn"` ở `godot/may_chu.cfg`.
- Vị trí, chat và giọng nói đi qua UDP chưa mã hóa; mật khẩu thì chỉ đi qua HTTPS. Muốn mã hóa luôn thì đặt `cert`, `cert_key` trong `may-chu.cfg` và `dtls=true` trong game.

## Kiểm thử
`node --no-warnings --test 'server/backend/*.test.mjs'` và `bash godot/tests/check_net.sh` (2 game đầy đủ + 1 máy chủ; `KILL=1` máy chủ chết đột ngột; `LOGIN=1` màn hình đăng nhập; `CARS=1` xe; `GOODS=1` tiền, balo, máu, đánh nhau; `SCENE=1` xe NPC, xe buýt; `SCENE=2` thuyền, người dẫn thoát; `GOI=/opt/catba` dùng bản đã cài; `N=1` đổi cổng để chạy song song).

## Chưa làm
Xe méo, vỡ kính và xe NPC cháy chưa truyền sang máy khác. Khách đi xe ôm, taxi của mỗi người chơi là riêng. Chưa chạy thử trên Windows (`CHAY-THU-2-NGUOI.bat`), trên VPS thật và qua Internet.
