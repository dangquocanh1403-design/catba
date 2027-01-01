# Máy chủ CAT BA LIFE RP (v108, v111)

Ba phần tách rời: **Game** (thư mục `godot/`), **máy chủ game** (cũng mã Godot, chạy không màn hình, UDP 24600) và **Backend** (Node, HTTP 8787, cơ sở dữ liệu SQLite).

## Chạy thử trên Windows
Cần Node.js 22.13 trở lên. Mở dự án bằng Godot một lần cho nó nhập tài nguyên, rồi chạy `server\CHAY-THU-2-NGUOI.bat`.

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
Có địa chỉ Backend thì màn hình đăng ký, đăng nhập của game dùng tài khoản trên máy chủ (khác với tài khoản lưu trên máy khi chơi một mình). Nhân vật trên máy chủ là bản chính, tải về mỗi lần đăng nhập. Chat toàn máy chủ; giọng nói chỉ tới người trong 35 m. Tiền, balo, máu, nghề nghiệp vẫn lưu trên máy người chơi.

## Xe (v111)
Xe đậu sẵn đánh số theo `data/vehicles.json`; xe mua, thuê, lấy của NPC có mã 1000 + slot, mỗi người một chiếc. Máy chủ quyết định ai được lái, ai ngồi ghế nào, nhớ chỗ đậu và xăng; máy người lái tính vật lý. Xe bỏ không 2 phút mà không ai trong 150 m thì về chỗ gốc; máy chủ khởi động lại thì mọi xe về chỗ gốc. Xe méo, vỡ kính chưa truyền sang máy khác.

## Thử tải (v111)
`bash godot/tests/check_load.sh "32 64 100" [--wide]`: kết nối thật, gửi 15 lần mỗi giây, không dựng map. Đo trên máy 4 nhân dùng chung cho cả máy chủ và người giả; một nhịp có 66 ms để làm xong:

| Người | Đứng ở đâu | Nhịp nặng nhất | CPU (một nhân) | Máy chủ gửi | Kết quả |
|---|---|---|---|---|---|
| 32 | cùng một chỗ | 5 ms | 5 % | 2,4 Mbit/s | tốt |
| 100 | cùng một chỗ | 23 ms | 22 % | 24 Mbit/s | tốt |
| 200 | cùng một chỗ | 91 ms | 76 % | 96 Mbit/s | đủ dữ liệu, sát giới hạn |
| 250 | cùng một chỗ | | | 103 Mbit/s | quá tải, rớt 20 người |
| 300 | rải trong bán kính 1,5 km | 109 ms | 49 % | 12 Mbit/s | chạy được, có nhịp trễ |

RAM khoảng 100 MB. Chưa đo FPS của máy người chơi khi có nhiều người đứng cạnh nhau, chưa đo qua Internet.

## Kiểm thử
`node --no-warnings --test 'server/backend/*.test.mjs'` và `bash godot/tests/check_net.sh` (2 game đầy đủ + 1 máy chủ; `KILL=1` máy chủ chết đột ngột; `LOGIN=1` màn hình đăng nhập; `CARS=1` xe; `N=1` đổi cổng để chạy song song).

## Chưa làm
Nhảy trạm trên xe buýt tính là dịch chuyển nên người thường bị kéo về. Chưa đồng bộ thuyền, xe buýt, xe và người NPC (mỗi máy tự chạy riêng); đánh nhau giữa người chơi; tiền, balo, máu do máy chủ giữ; gói cài lên VPS.
