# Nguồn âm thanh

Dựng bằng `tools/make-sounds.py`. Tất cả là bản ghi âm có giấy phép CC0 1.0 (dùng tự do, không bắt buộc ghi tên). Không có tiếng nào thu tại Cát Bà.

Bản ghi trên freesound.org, lấy qua bộ ESC-50 (github.com/karolpiczak/ESC-50, giấy phép từng đoạn ghi trong tệp LICENSE của bộ đó; chỉ lấy các đoạn CC0):

| Tệp | Đoạn ESC-50, số bản ghi freesound, người thu |
|---|---|
| `bien` (sóng biển) | 4-182613-A, B (Carlvus); 5-208810-A, B (monotraum); 2-125966-A (Ryding); 4-204618-A (jareilly) |
| `chim` | 4-187769-B (dwareing); 4-223127-A, 4-182795-A, 4-223125-A (keweldog) |
| `de` (dế đêm) | 4-163697-A (Znalac); 5-210540-A (Sclolex); 4-202749-A (rayjensen) |
| `gio` | 3-117504-A, B (klangfabrik); 1-29532-A (eliasheuninck) |
| `may_thuyen`, `may_mau` (máy dầu) | 5-243773-B (fastson) |
| `may_ca_no` | 4-186936-A (ReadeOnly) |
| `ga_1`, `ga_2` (gà gáy) | 4-208021-A (cocoricosound); 5-233160-A (JarredGibb) |
| `uong` | 4-194808-A (odditonic) |
| `an` | 5-204114-A (marcjunker) |
| `nuoc_1` đến `nuoc_3` (khỏa nước khi bơi) | 5-208810-A (monotraum) |

Kenney (kenney.nl), CC0:

| Tệp | Gói |
|---|---|
| `chan_da`, `chan_co`, `chan_go`, `chan_cat` (bước chân) | Impact Sounds 1.0: footstep_concrete, grass, wood, snow. Bước trên cát dùng tiếng bước trên tuyết |
| `ui_*` (nút bấm) | Interface Sounds 1.0 (github.com/Calinou/kenney-interface-sounds): tick_002, click_002, open_001, close_001, confirmation_001, error_004 |

Tiếng xe, dựng bằng `tools/make-vehicle-sounds.py`, cũng là các đoạn CC0 của bộ ESC-50:

| Tệp | Đoạn ESC-50, người thu |
|---|---|
| `may_oto`, `de_oto` | 4-186935-A (ReadeOnly) |
| `may_xe_may`, `de_xe_may` | 3-119455-A (lmbubec) |
| `may_xe_dien` | tự tổng hợp, không phải bản ghi âm |
| `lan_banh` (bánh lăn) | 3-117504-A (klangfabrik), tiếng gió đã lọc |
| `coi_oto` | 2-125520-A (krissyeliot) |
| `coi_xe_may` (xe máy, xe điện) | 1-17124-A (cognito perceptu) |
| `cua_xe_dong`, `cua_xe_mo`, `va_cham` | tiếng gõ gỗ 1-81001-A (payattention), tiếng bấm 2-146877-A (tgfcoder), đã hạ tông |

Tiếng đội mũ bảo hiểm, thắt dây an toàn (v86), dựng bằng `tools/make-safety-sounds.py`:

| Tệp | Nguồn |
|---|---|
| `day_cai` (khóa dây), `mu_cai` (khóa quai mũ) | 2-146877-A (tgfcoder), 1-81001-A (payattention), ESC-50, CC0, đã đổi tông |
| `day_keo` (rút dây), `mu_doi` (úp mũ) | 3-117504-A (klangfabrik), ESC-50, CC0, tiếng gió đã lọc |
| `chuong_day` (chuông nhắc thắt dây) | tự tổng hợp, không phải bản ghi âm |

Tiếng va chạm (v63), dựng bằng `tools/make-crash-sounds.py`, đoạn ghi lấy qua ESC-50, đều CC0:

| Tệp | Nguồn |
|---|---|
| `vo_kinh_1`, `vo_kinh_2` | 3-203371-A, 3-203373-A (C_Rogers) |
| `dam_xe_1`, `dam_xe_2` | kính 3-203371-A, 3-203373-A (C_Rogers), gõ gỗ 1-81001-A (payattention) hạ tông; tiếng tôn móp là tổng hợp |
| `dam_nhe`, `nga` | gõ gỗ 1-81001-A (payattention); phần trầm và tôn mỏng là tổng hợp |
| `no` | 2-117616-A (soundmary) hạ tông, sấm 4-156993-A (chrscrwfrd18); phần trầm là tổng hợp |
| `chay_xe` | 4-182369-A, 4-181563-A (kingsrow) |
| `truot_banh` | tổng hợp hoàn toàn |
| `dam_trung`, `vung_tay` (đánh nhau, v66) | gõ gỗ 1-81001-A (payattention) hạ tông; phần còn lại là tổng hợp |

Tiếng đổ xăng (v89), dựng bằng `tools/make-pump-sounds.py`: `may_bom_xang` (máy bơm), `voi_nhac` (nhấc, treo vòi), `voi_cam` (cắm, rút), `voi_ngat` (đầy bình, cò tự nhả). Tổng hợp hoàn toàn, không phải bản ghi âm.

## Xe đạp (v97)

`chuong_xe_dap`, `lip_xe_dap`: tiếng tổng hợp bằng `tools/make-cycle-sounds.py`, không phải bản ghi âm.

Tiếng máy ATM đếm tiền (v95), dựng bằng `tools/make-atm-sound.py`: `may_dem_tien`. Tổng hợp hoàn toàn, không phải bản ghi âm.
