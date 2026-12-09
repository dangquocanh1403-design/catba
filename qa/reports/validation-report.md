# Báo cáo kiểm tra GIS tự động — Xanh Island

Tạo lúc: 2026-12-09T05:59:08.539Z  
Kết quả chung: **❌ FAIL** (FAIL: 4, PASS: 5, BLOCKED: 1, WARN: 1)

Phép biến đổi game đang dùng: gốc UTM48 = [713384.933, 2300262.0052], 0.00625 đơn vị/mét.

| ID | Kiểm tra | Trạng thái |
|---|---|---|
| T01 | Một điểm gốc và một tỷ lệ duy nhất | ❌ FAIL |
| T02 | Chuyển đổi tọa độ hai chiều (GIS ↔ game) | ✅ PASS |
| T03 | Điểm kiểm tra độc lập (có tọa độ GIS đã biết) | ⛔ BLOCKED |
| T04 | Tỷ lệ khoảng cách | ✅ PASS |
| T05 | Footprint: hợp lệ, không xoay/méo, đúng diện tích | ⚠️ WARN |
| T06 | Đối tượng nằm trong phạm vi ranh giới dự án | ❌ FAIL |
| T07 | Chồng lấn giữa các footprint/vùng | ❌ FAIL |
| T08 | Đường xuyên qua footprint công trình | ❌ FAIL |
| T09 | Mạng lưới đường: giao cắt bất thường và liên tục | ✅ PASS |
| T10 | Đối tượng trùng lặp và ID ổn định | ✅ PASS |
| T11 | Nhãn độ tin cậy VERIFIED / ESTIMATED / UNKNOWN | ✅ PASS |

## T01 — Một điểm gốc và một tỷ lệ duy nhất: ❌ FAIL

điểm gốc đang dùng (lon 107.05, lat 20.79) lệch 6925.6 m so với điểm gốc quy định trong CONTEXT.md (lon 107.0475, lat 20.7275); tỷ lệ đang dùng là 0.00625 đơn vị/mét (≈ 1:160), CONTEXT.md quy định 1:1

```json
{
  "copiesChecked": 4,
  "inconsistentCopies": 0,
  "originDeltaToSpecM": 6925.64,
  "worldUnitsPerMeter": 0.00625
}
```

Chi tiết (5/5):

- src/game/mapConfig.ts: origin=[713384.933,2300262.0052], scale=0.00625
- scripts/build-runtime-map.mjs: origin=[713384.933,2300262.0052], scale=0.00625
- scripts/audit-xanh-island-accuracy.mjs: origin=[713384.933,2300262.0052], scale=0.00625
- public/data/runtime-map/metadata.json: origin=[713384.933,2300262.0052], scale=0.00625
- Ghi chú: mapConfig.ts đặt z = +(northing − gốc); CONTEXT.md mục 3.3 mô tả Z = −(northing − gốc). Cần xác nhận quy ước trục mà renderer dùng.

## T02 — Chuyển đổi tọa độ hai chiều (GIS ↔ game): ✅ PASS

9536 đỉnh; sai số tối đa UTM↔WGS84 0 mm, UTM↔game 0 mm; lệch so với điểm tham chiếu CONTEXT.md 0.052 mm. Đối chiếu chéo với mapConfig.ts: PASS (0.0025 mm). Lưu ý: kiểm tra này chỉ xác nhận phép toán, không xác nhận vị trí địa lý của dữ liệu.

```json
{
  "vertices": 9536,
  "maxUtmWgs84RoundTripMm": 0,
  "maxUtmGameRoundTripMm": 0,
  "referencePointErrorMm": 0.0521,
  "crossCheckMapConfig": "PASS",
  "thresholdMm": 1
}
```

## T03 — Điểm kiểm tra độc lập (có tọa độ GIS đã biết): ⛔ BLOCKED

Chưa có file qa/independent-checkpoints.json (hoặc rỗng). Cần tối thiểu 6 điểm đo độc lập, không dùng để nắn ảnh quy hoạch. Xem qa/independent-checkpoints.example.json.

```json
{
  "checkpoints": 0,
  "required": 6
}
```

## T04 — Tỷ lệ khoảng cách: ✅ PASS

23569 cặp điểm: sai lệch tỷ lệ game/UTM tối đa 2.23e-13 (ngưỡng 1e-9). Méo lưới UTM trong vùng dữ liệu tối đa 0.0163% (ngưỡng 0.05%). Khoảng cách trong game là khoảng cách lưới UTM, không phải khoảng cách trắc địa; chênh lệch ở mức trên.

```json
{
  "pairs": 23569,
  "maxScaleRelativeError": 2.2343238370581275e-13,
  "maxGridScaleDeviationPct": 0.01633
}
```

## T05 — Footprint: hợp lệ, không xoay/méo, đúng diện tích: ⚠️ WARN

Hình học nhất quán, nhưng có footprint lệch diện tích khai báo.

```json
{
  "buildings": {
    "rings": 315,
    "invalid": 0,
    "selfIntersections": 0,
    "declaredAreaMismatch": 1,
    "maxAreaDistortion": 2.566835632933362e-13,
    "maxAngleDistortionDeg": 3.822719918389339e-11
  },
  "parks": {
    "rings": 5,
    "invalid": 0,
    "selfIntersections": 0,
    "declaredAreaMismatch": 0,
    "maxAreaDistortion": 1.9984014443252818e-15,
    "maxAngleDistortionDeg": 5.542233338928781e-13
  },
  "beaches": {
    "rings": 1,
    "invalid": 0,
    "selfIntersections": 0,
    "declaredAreaMismatch": 1,
    "maxAreaDistortion": 9.992007221626409e-16,
    "maxAngleDistortionDeg": 5.400124791776761e-13
  },
  "plan-blocks": {
    "rings": 12,
    "invalid": 0,
    "selfIntersections": 0,
    "declaredAreaMismatch": 0,
    "maxAreaDistortion": 1.554312234475219e-14,
    "maxAngleDistortionDeg": 9.947598300641403e-13
  },
  "boundary": {
    "rings": 1,
    "invalid": 0,
    "selfIntersections": 0,
    "declaredAreaMismatch": 0,
    "maxAreaDistortion": 5.551115123125783e-16,
    "maxAngleDistortionDeg": 3.979039320256561e-13
  }
}
```

Chi tiết (2/2):

- buildings:way/1460535514: diện tích khai báo 192.13 m², tính lại 148.2 m² (22.8%)
- beaches:ladies-beach-estimated: diện tích khai báo 30123.47 m², tính lại 20545.3 m² (31.8%)

## T06 — Đối tượng nằm trong phạm vi ranh giới dự án: ❌ FAIL

16 đối tượng của dự án nằm ngoài/cắt qua ranh giới.

```json
{
  "parks": {
    "inside": 2,
    "partial": 3,
    "outside": 0
  },
  "beaches": {
    "inside": 0,
    "partial": 1,
    "outside": 0
  },
  "plan-blocks": {
    "inside": 11,
    "partial": 0,
    "outside": 1
  },
  "landmarks": {
    "inside": 28,
    "partial": 0,
    "outside": 11
  },
  "buildings (dữ liệu nền, chỉ thông tin)": {
    "inside": 43,
    "partial": 14,
    "outside": 258
  },
  "roads (dữ liệu nền, chỉ thông tin)": {
    "inside": 0,
    "partial": 9,
    "outside": 26
  }
}
```

Chi tiết (16/16):

- parks:thanh-long-park cắt qua ranh giới dự án
- parks:bach-ho-park cắt qua ranh giới dự án
- parks:huyen-vu-park cắt qua ranh giới dự án
- beaches:ladies-beach-estimated cắt qua ranh giới dự án
- plan-blocks:xanh-sky-25f-01 nằm ngoài ranh giới dự án
- landmarks:thanh-long-20 nằm ngoài ranh giới dự án
- landmarks:thanh-long-22 nằm ngoài ranh giới dự án
- landmarks:thanh-long-23 nằm ngoài ranh giới dự án
- landmarks:thanh-long-24 nằm ngoài ranh giới dự án
- landmarks:huyen-vu-30 nằm ngoài ranh giới dự án
- landmarks:huyen-vu-31 nằm ngoài ranh giới dự án
- landmarks:huyen-vu-32 nằm ngoài ranh giới dự án
- landmarks:huyen-vu-33 nằm ngoài ranh giới dự án
- landmarks:huyen-vu-34 nằm ngoài ranh giới dự án
- landmarks:huyen-vu-35 nằm ngoài ranh giới dự án
- landmarks:huyen-vu-37 nằm ngoài ranh giới dự án

## T07 — Chồng lấn giữa các footprint/vùng: ❌ FAIL

25 cặp chồng lấn ≥ 1% diện tích đối tượng nhỏ hơn (và ≥ 0.5 m²), trong đó 15 cặp là xung đột giữa các footprint (công trình/khối quy hoạch) và 10 cặp liên quan công viên/bãi biển. Diện tích chồng lấn là xấp xỉ lấy mẫu lưới.

```json
{
  "objects": 333,
  "candidatePairs": 274,
  "overlappingPairs": 25,
  "footprintConflicts": 15,
  "byKind": {
    "buildings × plan-blocks": 6,
    "buildings × buildings": 9,
    "parks × plan-blocks": 8,
    "parks × parks": 1,
    "beaches × parks": 1
  }
}
```

Chi tiết (25/25):

- parks:chu-tuoc-beach-park ↔ beaches:ladies-beach-estimated: 12111.6 m² (59% đối tượng nhỏ hơn)
- parks:central-park ↔ plan-blocks:boutique-4f-01: 4547 m² (58% đối tượng nhỏ hơn)
- parks:bach-ho-park ↔ plan-blocks:xanh-sky-25f-02: 4504.6 m² (100.1% đối tượng nhỏ hơn)
- parks:central-park ↔ plan-blocks:boutique-5f-01: 2442.2 m² (37.3% đối tượng nhỏ hơn)
- parks:thanh-long-park ↔ plan-blocks:xanh-sky-25f-01: 2178.9 m² (47.3% đối tượng nhỏ hơn)
- parks:central-park ↔ plan-blocks:boutique-3f-02: 1921.4 m² (31.5% đối tượng nhỏ hơn)
- parks:central-park ↔ plan-blocks:boutique-4f-02: 1696.6 m² (29% đối tượng nhỏ hơn)
- parks:chu-tuoc-beach-park ↔ plan-blocks:hotel-10f-01: 1601.6 m² (100% đối tượng nhỏ hơn)
- parks:central-park ↔ plan-blocks:boutique-5f-02: 1339.7 m² (24.5% đối tượng nhỏ hơn)
- parks:chu-tuoc-beach-park ↔ parks:thanh-long-park: 655.2 m² (2.4% đối tượng nhỏ hơn)
- buildings:overture/3dafd80e-3acb-4e5c-a6fc-ab100e4fe4a2 ↔ plan-blocks:boutique-3f-01: 167.3 m² (45.3% đối tượng nhỏ hơn)
- buildings:overture/e44f9241-7ef9-4ea2-883d-49e8a9b5e93c ↔ plan-blocks:boutique-4f-01: 61.8 m² (99.8% đối tượng nhỏ hơn)
- buildings:overture/5f5972bf-74e9-41f7-b158-36d0ed523470 ↔ plan-blocks:boutique-4f-01: 35 m² (100.2% đối tượng nhỏ hơn)
- buildings:overture/95dc1ac8-90ec-4c46-beee-c6130e9ababc ↔ plan-blocks:boutique-3f-01: 20.4 m² (12.4% đối tượng nhỏ hơn)
- buildings:overture/f6c7894e-3d6a-4676-8d90-db246018df07 ↔ plan-blocks:boutique-3f-01: 12.3 m² (2.3% đối tượng nhỏ hơn)
- buildings:overture/7636e67b-a2ec-4108-8083-9b088701e852 ↔ plan-blocks:boutique-3f-01: 6.4 m² (12.7% đối tượng nhỏ hơn)
- buildings:overture/73905daf-6852-41a3-8c4c-805a95da9dbc ↔ buildings:overture/781dc070-76a6-4f7a-b49d-8add69f45553: 3.1 m² (4.3% đối tượng nhỏ hơn)
- buildings:overture/f24d51a6-391a-4b0c-815c-4e69cda61a7e ↔ buildings:overture/9a64518d-3254-482b-ab32-7dd1e742a84d: 2.5 m² (14.2% đối tượng nhỏ hơn)
- buildings:overture/658b78f6-60eb-4cbf-a7d1-213858c071d9 ↔ buildings:overture/48951df0-225f-4deb-bfbb-fa2ab7c3c22c: 2.4 m² (23.5% đối tượng nhỏ hơn)
- buildings:overture/eaf37844-8d86-4a0a-ac50-d7e5da8e7e71 ↔ buildings:overture/d68703b7-c86b-4e24-ab29-a80743880815: 2.2 m² (2.1% đối tượng nhỏ hơn)
- buildings:overture/bece1e01-50f6-49d6-8132-84c0b01c7616 ↔ buildings:overture/843c5579-0b6a-4570-9533-3fc8b645ad8d: 2.1 m² (17.8% đối tượng nhỏ hơn)
- buildings:overture/358d9b01-3edd-4977-81c6-a439d106fc1a ↔ buildings:overture/18a448d0-980e-44f1-aa08-b312190b9a04: 1.9 m² (2.8% đối tượng nhỏ hơn)
- buildings:overture/18a448d0-980e-44f1-aa08-b312190b9a04 ↔ buildings:overture/0ffe822b-54ae-4db5-bd69-721256aeaef1: 1.8 m² (1.5% đối tượng nhỏ hơn)
- buildings:overture/3f02eb6d-4e89-4db1-b1fa-46f00f545e09 ↔ buildings:overture/5f7015f7-fb32-4daf-bcb4-5edd6716bd54: 0.9 m² (2% đối tượng nhỏ hơn)
- buildings:overture/8fd8063c-999b-401f-99d5-e7949e19168a ↔ buildings:overture/358d9b01-3edd-4977-81c6-a439d106fc1a: 0.7 m² (2% đối tượng nhỏ hơn)

## T08 — Đường xuyên qua footprint công trình: ❌ FAIL

5 trường hợp (0 với công trình nền, 5 với khối quy hoạch) có đoạn đường nằm trong footprint ≥ 0.5 m.

```json
{
  "hits": 5,
  "withBuildings": 0,
  "withPlanBlocks": 5,
  "exemptBridgeTunnelLayer": 0
}
```

Chi tiết (5/5):

- roads:way/1487179636 (residential) ↔ plan-blocks:boutique-4f-01: 48.6 m trong footprint
- roads:way/1487179636 (residential) ↔ plan-blocks:boutique-5f-02: 34.7 m trong footprint
- roads:way/1487179636 (residential) ↔ plan-blocks:boutique-4f-02: 115.6 m trong footprint
- roads:way/1563998937 (residential) ↔ plan-blocks:boutique-5f-02: 39.5 m trong footprint
- roads:way/1563998937 (residential) ↔ plan-blocks:boutique-4f-02: 17.7 m trong footprint

## T09 — Mạng lưới đường: giao cắt bất thường và liên tục: ✅ PASS

35 tuyến; 0 giao cắt không có nút chung; 0 nút giao thiếu đỉnh chung; 0 tuyến có đoạn dài 0; 1 thành phần liên thông; 7 đầu mút cụt (thông tin — đường kết thúc ở rìa vùng dữ liệu là bình thường). Không tự nối đường: các điểm đứt chỉ được báo cáo.

```json
{
  "roads": 35,
  "crossingsWithoutNode": 0,
  "missingNodes": 0,
  "zeroLengthSegments": 0,
  "connectedComponents": 1,
  "danglingEndpoints": 7
}
```

## T10 — Đối tượng trùng lặp và ID ổn định: ✅ PASS

0 ID trùng, 0 hình học trùng hệt, 0 công trình gần như trùng, 0 đối tượng thiếu ID.

```json
{
  "duplicateIds": 0,
  "duplicateGeometries": 0,
  "nearDuplicateBuildings": 0,
  "missingIds": 0
}
```

## T11 — Nhãn độ tin cậy VERIFIED / ESTIMATED / UNKNOWN: ✅ PASS

0 đối tượng VERIFIED không đủ ≥ 2 nguồn độc lập; 0 đối tượng chưa khai báo geometry_status (hiện được coi là UNKNOWN). Lưu ý: bản ghi Overture lấy lại từ OpenStreetMap không phải nguồn thứ hai độc lập (tính theo trường dataset). Số liệu theo lớp xem metrics. Script không tự đổi nhãn.

```json
{
  "boundary": {
    "VERIFIED": 0,
    "ESTIMATED": 1,
    "UNKNOWN": 0,
    "undeclared": 0
  },
  "coastline": {
    "VERIFIED": 0,
    "ESTIMATED": 0,
    "UNKNOWN": 1,
    "undeclared": 0
  },
  "roads": {
    "VERIFIED": 0,
    "ESTIMATED": 0,
    "UNKNOWN": 35,
    "undeclared": 0
  },
  "buildings": {
    "VERIFIED": 0,
    "ESTIMATED": 315,
    "UNKNOWN": 0,
    "undeclared": 0
  },
  "parks": {
    "VERIFIED": 0,
    "ESTIMATED": 5,
    "UNKNOWN": 0,
    "undeclared": 0
  },
  "beaches": {
    "VERIFIED": 0,
    "ESTIMATED": 1,
    "UNKNOWN": 0,
    "undeclared": 0
  },
  "plan-blocks": {
    "VERIFIED": 0,
    "ESTIMATED": 12,
    "UNKNOWN": 0,
    "undeclared": 0
  },
  "landmarks": {
    "VERIFIED": 0,
    "ESTIMATED": 39,
    "UNKNOWN": 0,
    "undeclared": 0
  }
}
```

---
Báo cáo chỉ phản ánh các kiểm tra tự động trên dữ liệu hiện có. Các lớp ESTIMATED không thể trở thành VERIFIED nếu chưa có điểm kiểm tra độc lập (T03).
