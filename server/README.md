# Máy chủ CAT BA LIFE RP (v108, phần 1)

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

## Kiểm thử
`node --no-warnings --test 'server/backend/*.test.mjs'` và `bash godot/tests/check_net.sh` (2 game đầy đủ + 1 máy chủ; `KILL=1` để thử máy chủ chết đột ngột).

## Chưa làm (phần 2)
Nhảy trạm trên xe buýt tính là dịch chuyển nên người thường bị kéo về. Nối màn hình đăng nhập (`Account.remote`, v106) và khung chat, giọng nói (v107) vào `Net`; đồng bộ xe, thuyền, xe buýt, NPC; đánh nhau giữa người chơi; tiền, balo, máu do máy chủ giữ; phân vùng dạng lưới và gửi thưa ở xa; thử tải nhiều người; gói cài VPS.

Ý chính cho phần 2: xe đánh số theo `data/vehicles.json`, máy chủ giữ ghế và chỗ đậu; `Vehicle` cần cờ không tự tính vật lý khi người khác lái; xe NPC do máy chủ lái trên `data/traffic.*`; xe buýt và người đi bộ tính theo `world.uptime`.
