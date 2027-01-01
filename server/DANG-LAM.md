# v108, máy chủ nhiều người chơi: đang làm dở (dừng 01/01/2027 để tiết kiệm token)

Nhánh này dựa trên main (v103) và v104 (PR 36). CHƯA gộp vào main: phần Godot chưa chạy thử lần nào.

Xong: `server/backend/` (Node 22, SQLite, 2 bài thử đạt: `node --test 'server/backend/*.test.mjs'`).
Viết rồi, chưa chạy: `godot/scripts/net/{proto,api,net_link,world,net}.gd`, `godot/tools/make-net-world.gd` (chưa chạy nên chưa có data/net_world.json), `godot/may_chu.cfg`, autoload `Net`.

Còn phải làm:
1. `net/server.gd` + `scenes/server.tscn`: các hàm `on_hello/ready/bye/move/travel/take/park/act/dress/chat/voice`; `SceneMultiplayer.server_relay=false`; vé qua `/v1/server/redeem`; nhịp báo `/v1/server/beat`; lưu `/v1/server/save`; cấu hình cổng, số người; log, CPU/RAM; giới hạn tần suất từng RPC. Chế độ thử không Backend chỉ khi bind 127.0.0.1.
   - Kiểm tra di chuyển: ngân sách quãng đường theo tốc độ tối đa (đi bộ 8,5 m/s, xe theo net_world.json), sai thì `place()` kéo về; đối chiếu độ cao với DEM. Phím dịch chuyển nhanh đi qua `travel()`, tắt được bằng cấu hình.
   - Interest Management: lưới 128 m, vào 320 m, ra 380 m, tối đa 80 người gần nhất; xa thì gửi thưa hơn (15, 5, 2,5 lần/giây). Gói của mỗi người đóng một lần rồi chép cho mọi người xem.
   - Xe: số thứ tự trong `data/vehicles.json`, máy chủ giữ ghế và chỗ đậu, mỗi xe có số phiên bản để gửi khi người chơi tới gần.
   - Xe NPC chạy trên `data/traffic.f32/json` do máy chủ lái; xe buýt, người đi bộ tính theo `world.uptime`.
2. `net/client.gd`, `net/person.gd` (kế thừa Player, ghi đè _ready/_process/_physics_process/snap_camera), `net/screen.gd` (màn hình kết nối). Nội suy theo giờ `t` của người gửi, trễ khoảng 150 ms. Mặc đồ bằng `CharBody.OTHERS`, mỗi lúc một người.
   - Vehicle cần cờ `puppet` (shove, blasted, board bỏ qua); Fleet tắt tự trả xe về chỗ; Traffic._keep tắt khi đang online; Fight._land báo cú đánh trúng người chơi khác.
3. Nối tài khoản: `Account.remote` (luồng đăng nhập, v106), chat và giọng nói (v107): hợp đồng nằm ở net.gd.
4. Thử: 2 máy khách thật cùng một máy chủ, mất kết nối, thử tải tăng dần số người (nhiều NetNode trong một tiến trình bằng `SceneTree.set_multiplayer`), `tests/check_net.gd`.
5. Triển khai: systemd, Caddy, gói máy chủ nhẹ, `.bat` chạy thử trên Windows, `server/README.md`.
