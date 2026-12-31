# Nguồn mẫu xe

Tự dựng bằng `tools/make-vehicles.py` (Blender bpy, kèm `tools/vehicle_kit.py`), không dùng mẫu 3D hay ảnh của người khác. Vỏ in chữ của xe điện (`xe_dien_*.webp`) tự vẽ.

| Tệp | Là xe gì | Dựa vào |
|---|---|---|
| `xe_dien` | xe điện du lịch hở, 14 chỗ | ảnh xe điện chạy ở Cát Bà (chỉ xem, không chép): sunparadiseland.com các bài về xe điện Cát Bà, nhandan.vn (xe điện Phù Long – Xanh Island). Vàng "GREEN ISLAND" và xanh ngọc "CITY TOUR" là hai màu xe thấy trong ảnh |
| `oto_gam_cao`, `oto_bon_cua` | ô tô gầm cao, ô tô bốn cửa | dáng chung, không theo hãng nào |
| `xe_tay_ga`, `xe_so` | xe tay ga, xe số | hai loại xe máy hay cho thuê ở Cát Bà, dáng chung, không theo hãng nào |
| `xe_khach` | xe khách 10,6 m | xe chạy tuyến Hà Nội – Cát Bà trên catbaexpress.com; ảnh Kia Granbird trên Wikimedia Commons |
| `xe_buyt_hong` | xe buýt sàn thấp số 14, hồng, trắng, dải xanh, hai cửa | ảnh xe buýt Cát Bà ở catbaduky.vn/xe-buyt-cat-ba và quangthangcatba.com/xe-buyt-cat-ba |
| `xe_buyt_kem` | xe buýt nhỏ kem, đỏ, xanh than, có rèm, một cửa | ảnh xe buýt Cát Bà – Vườn quốc gia – Gia Luận ở catbaexpress.com và dulichcatba |
| `xe_buyt_xanh` | xe buýt điện xanh lá, hai cửa | tuoitre.vn, nhandan.vn (xe buýt điện Phù Long – Xanh Island) |
| `xe_16_cho` | xe 16 chỗ | xe đưa đón trên catbaexpress.com |
| `oto_taxi` | taxi điện xanh ngọc | ảnh taxi điện VF e34 trên Wikimedia Commons |
| `oto_nho` | ô tô nhỏ năm cửa | ảnh Kia Morning trên Wikimedia Commons |
| `oto_ban_tai` | xe bán tải | ảnh Ford Ranger, Mitsubishi Triton trên Wikimedia Commons |
| `xe_tai` | xe tải nhỏ thùng kín | ảnh Kia Bongo, Hyundai Porter trên Wikimedia Commons |
| `xe_con_tay` | xe côn tay 150 | ảnh Yamaha Exciter / MX King 150 trên Wikimedia Commons |
| `xe_cao_cao` | xe cào cào 150 | ảnh Honda CRF150L trên Wikimedia Commons |
| `xe_ga_co` | xe ga cổ thân thép | ảnh Vespa 150 Sprint trên Wikimedia Commons |
| `xe_ga_lon` | xe tay ga phân khối lớn | dáng chung của dòng maxi-scooter |
| `xe_dap` | xe đạp phố khung thấp, giỏ mây trước, 26 inch | ảnh Thống Nhất New 26 và M26-01 ở dienmayxanh.com, ảnh xe đạp khung thấp có giỏ trên Wikimedia Commons |
| `xe_dap_dia_hinh` | xe đạp địa hình 26 inch, phuộc nhún, phanh đĩa | ảnh Vivente 26F2 ở dienmayxanh.com |

Ảnh ở trên chỉ để xem dáng và tỉ lệ, không chép vào game. Mẫu xe không mang tên hay logo hãng nào.

ESTIMATED: mọi kích thước (theo cỡ xe thường gặp), tốc độ, độ bám đường. TRANG TRÍ: chỗ đậu xe (`data/vehicles.json`), số xe 16 và 22, biển số để trống.

## Mũ bảo hiểm, dây an toàn (v86)

Dựng bằng mã (`scripts/helmet_mesh.gd`, `scripts/safety.gd`), không dùng mẫu 3D hay ảnh của bên ngoài, không ghi nhãn hiệu. Ảnh chỉ để xem hình dáng:

- Mũ nửa đầu có lưỡi trai, má da, khóa bấm nút đỏ: ảnh sản phẩm Royal M239 ở meta.vn/mu-bao-hiem-royal-m239-p112106 (hai ảnh, góc chéo và góc ngang).
- Mũ nửa đầu trắng, lưỡi trai đen ôm thái dương, nút tròn hai bên, hai gân dọc: ảnh "Half shell helmet" ở muji.com.vn.
- Đường đi của dây ba điểm, chốt và khóa: hình trong sách hướng dẫn Hyundai (ownersmanual.hyundai.com, mục Seat Belt Restraint System); dây, khóa nút đỏ: ảnh ở evkx.net/technology/safety/seatbelts.
- Lưỡi trai không nhô quá 50 mm: QCVN 2:2021/BKHCN.

ESTIMATED: kích thước mũ (vừa đầu nhân vật), chỗ gắn vòng dẫn dây và khóa trong từng xe (tính từ hông người lái), dây hai điểm trên xe điện du lịch.
