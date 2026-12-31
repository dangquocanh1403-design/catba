# Nguồn nhân vật người chơi (characters/player.glb)

Dựng bằng `tools/make-player.py`. Khuôn mặt là mặt chung, không theo người thật nào.

| Phần | Nguồn | Giấy phép |
|---|---|---|
| Thân hình, khuôn mặt, xương | MakeHuman / MPFB (github.com/makehumancommunity/mpfb2, dữ liệu trong `src/mpfb/data`) | CC0 1.0 |
| Da, mắt, lông mày, lông mi, quần áo, giày | Gói `legacy-mh_system_CC0.zip` (github.com/Makehuman-2/MH2_Asset_Repository_CCO, bản phát hành "CC0"): young_asian_male, low-poly + brown_eye, eyebrow001, eyelashes01, male_casualsuit06, shoes06 | CC0 1.0 |
| Tóc | Gói `legacy-community_hair_pack1_CC0.zip` (cùng kho), mẫu hair_05 của culturalibre | CC0 1.0 |
| Động tác | Universal Animation Library (Quaternius, bản miễn phí; glTF lấy từ github.com/J-Ponzo/gltf-universal-animation-library) | CC0 1.0 |

Đã sửa: áo thun trơn màu xanh xám (bỏ hình in có sẵn), quần bò sẫm hơn, tóc đen, bỏ phần da nằm dưới quần áo,
chuyển động tác sang xương mới và rút ngắn sải chân cho khớp tốc độ trong game.

# Nguồn người đi dạo, người chợ, học sinh (characters/crowd_*.webp, data/crowd.json, data/crowd.u8)

Dựng bằng `tools/make-crowd.py`, vẽ bằng `scripts/crowd.gd`. Có 9 kiểu người, đều là mặt chung, không theo người thật nào.
Vị trí và số người là trang trí, không phải dữ liệu.

| Phần | Nguồn | Giấy phép |
|---|---|---|
| Thân hình, xương | MakeHuman / MPFB như trên | CC0 1.0 |
| Da, mắt, lông mày, tóc, quần áo, giày | Gói `legacy-mh_system_CC0.zip` như trên: young/middleage_asian_male và _female, brown_eye, eyebrow001, short02, short04, long01, bob01, braid01, ponytail01, male_casualsuit03 và 06, female_casualsuit01, female_elegantsuit01, shoes01, 03, 05 | CC0 1.0 |
| Động tác đứng, nói chuyện, đi | Universal Animation Library như trên | CC0 1.0 |
| Nón lá, cặp sách, khăn quàng đỏ | tự dựng trong `tools/make-crowd.py` | của dự án |

# Nguồn bác sĩ, điều dưỡng, công an, cảnh sát giao thông (characters/crowd_bs_*, crowd_dieu_duong, crowd_ca_*, crowd_csgt)

Dựng bằng `tools/make-staff.py`: thân hình, da, tóc, giày, động tác cùng nguồn CC0 với người đi dạo ở trên; áo sơ mi male_casualsuit03, female_elegantsuit01, quần female_casualsuit01 (cùng gói CC0) cắt và nhuộm lại. Vạt áo blouse, mũ, thắt lưng, cầu vai, ve áo, ống nghe, gậy chỉ huy tự dựng. Mặt chung, không theo người thật nào; phù hiệu giản lược, không có tên hay số hiệu.

# Nguồn tượng pháo thủ (characters/fort_soldiers.glb)

Dựng bằng `tools/make-soldiers.py` từ `characters/player.glb` (CC0, nguồn ở trên): 6 tư thế, quân phục và mũ tự dựng trong công cụ, sơn xanh như tượng thật ở Pháo đài Thần công. Không theo người thật nào.

# Nguồn động vật (characters/animal_*.webp, data/animals.json, data/animals.u8)

Chó, mèo, khỉ vàng, gà, bồ câu, chim sẻ, cò trắng, diều hâu đều tự dựng trong dự án: `tools/make-animals.py` (cách dựng) và
`tools/animal_species.py` (hình dáng, màu lông, động tác từng loài). Không dùng mẫu, ảnh hay động tác của người khác; ảnh thật chỉ để xem.

# Nguồn động tác đánh nhau (characters/fight.res)

Dựng bằng `tools/make-fight-anims.gd`: đấm trái, đấm phải, trúng đòn lấy từ Universal Animation Library (Quaternius, CC0, như trên); đá, né, thủ thế tự đặt.

# Nguồn người tắm biển (characters/bather_*.webp, data/bathers.json, data/bathers.u8)

Dựng bằng `tools/make-bathers.py`, vẽ bằng `scripts/bathers.gd`. Có 9 kiểu người, đều là mặt chung, không theo người thật nào. Vị trí, số người là trang trí.

| Phần | Nguồn | Giấy phép |
|---|---|---|
| Thân hình, xương, da, mắt, lông mày, tóc, áo thun, quần (cắt thành quần đùi) | MakeHuman / MPFB và gói `legacy-mh_system_CC0.zip` như trên | CC0 1.0 |
| Động tác đứng, nói chuyện, đi, chạy, bơi, đứng nước, quỳ | Universal Animation Library như trên | CC0 1.0 |
| Động tác té nước, tung bóng, ngồi, nằm, vịn phao; áo phao, phao tròn, bóng, khăn, lâu đài cát | tự dựng trong dự án | của dự án |

# Nguồn động tác chạy, nhảy, ngồi (characters/move.res)

Dựng bằng `tools/make-move-anims.gd`: chạy bước nhỏ, chạy nhanh, nhảy lúc chạy, rơi cao, phanh gấp, lộn người, ngồi, đi khom đều tự đặt cho dự án. Lấy cảm giác di chuyển của GTA V làm mẫu, không dùng tệp hay động tác nào của game đó.

# Nguồn trình tạo nhân vật (male, female, hair, beards, tattoos, accessories, clothing, fabrics, thumbs, animations)

Dựng bằng `tools/nhan_vat/`. Mặt mẫu là mặt chung, không theo người thật nào. Không dùng tệp hay hình của GTA hoặc game khác.

| Phần | Nguồn | Giấy phép |
|---|---|---|
| Thân nam, nữ, các nét co giãn, da, mắt, lông mi | MakeHuman / MPFB (makehumancommunity) và gói `legacy-mh_system_CC0.zip` | CC0 1.0 |
| Phom gốc của áo, quần, đầm, giày, kính, trang sức (sau đó chỉnh phom, làm rủ, nướng nếp lại) | các gói MakeHuman CC0: `legacy-mh_system`, `legacy-dresses_pk1`, `legacy-CC0_Footwear_pk1`, `legacy-Glasses_CC0_pk1`, `legacy-jewelery_pack` | CC0 1.0 |
| Tóc, râu, lông mày, mũ, nón lá, túi, đồng hồ, khăn, khẩu trang, áo dài, vải và hoa văn | tự dựng trong dự án | của dự án |
| Một số hình xăm | biểu tượng của game-icons.net (Lorc, Delapouite và những người đóng góp), đã đổi màu, thêm bóng | **CC BY 3.0**, phải giữ dòng ghi công này: https://game-icons.net, https://creativecommons.org/licenses/by/3.0/ |
| Chữ trong hình xăm | phông chữ mở từ Fontsource | SIL OFL 1.1 |
| Ngồi ghế, ngồi xuống, đứng dậy, nói chuyện, nhảy múa | Universal Animation Library (Quaternius) | CC0 1.0 |
- `tattoos/bang_mau.webp`: tranh treo tường tiệm Quốc Tattoo, ghép từ chính các hình trong `tattoos/` (tools/bang_mau_xam.py), giữ nguyên giấy phép và dòng ghi công của từng hình.
