class_name Vehicle
extends CharacterBody3D
## Xe người chơi lái được: ô tô, xe máy, xe điện du lịch. Đầu xe quay về -Z, gốc ở mặt đường giữa hai trục bánh.
## Bốn (hai) bánh dò mặt đất bằng tia nên xe nghiêng theo dốc, leo gờ thấp, rơi khi hết đường; thân là khối lồi va chạm với nhà, tường, xe khác.
## Lên xe: đi tới bên cửa, mở cửa, ngồi vào, đóng cửa, nổ máy. Xuống xe làm ngược lại. Tốc độ, độ bám: ESTIMATED, chỉnh cho dễ lái.
## Danh sách xe trên bản đồ, phím bấm, đèn đêm: scripts/fleet.gd. Mẫu xe: scripts/vehicle_models.gd.

signal guest_seated(body: Node3D) # khách đã ngồi yên ở ghế sau
signal guest_left(body: Node3D) # khách đã rời ghế: xuống xe, văng ra, hoặc không lên kịp

enum {PARKED, COMING, ENTERING, DRIVING, LEAVING}

## Kích thước (m) khớp với tools/make-vehicles.py. top: tốc độ tối đa (km/h, hạ xuống cho giống xe thật theo yêu cầu 30/12/2026); push: gia tốc lúc xuất phát (m/s²), chọn để thời gian lên 60 km/h gần với xe thật; grip: gia tốc ngang tối đa khi cua.
## hips: hông người lái; feet: cổ chân; ajar: góc mở cửa; stand: chỗ đứng trước khi lên (hệ xe).
## box: thân vuông tới nóc; tilt: độ ngả vô lăng; climb: bước lên cao thêm chừng này khi vào xe.
const KINDS := {
	"oto_gam_cao": {"name": "ô tô gầm cao", "bike": false, "top": 140, "back": 5.0, "push": 2.96, "brake": 12, "grip": 9.0, "steer": 0.58,
		"axle": [-1.29, 1.29], "track": 0.768, "r": 0.335, "half": Vector3(0.89, 1.60, 2.10), "hips": Vector3(-0.37, 0.64, 0.10), "feet": [Vector3(-0.27, 0.36, -0.74), Vector3(-0.47, 0.36, -0.70)],
		"wheel": 0.185, "lean": -0.16, "stand": Vector3(-1.38, 0, 0.12), "door": true, "cam": 6.6, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.72, -2.0), Vector3(0.62, 0.72, -2.0)], "roof": 1.62},
	"oto_bon_cua": {"name": "ô tô bốn cửa", "bike": false, "top": 140, "back": 5.0, "push": 3.16, "brake": 12.5, "grip": 9.8, "steer": 0.56,
		"axle": [-1.34, 1.34], "track": 0.771, "r": 0.32, "half": Vector3(0.885, 1.42, 2.30), "hips": Vector3(-0.37, 0.52, 0.14), "feet": [Vector3(-0.27, 0.30, -0.76), Vector3(-0.47, 0.30, -0.72)],
		"wheel": 0.185, "lean": -0.26, "stand": Vector3(-1.38, 0, 0.12), "door": true, "cam": 6.4, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.66, -2.2), Vector3(0.62, 0.66, -2.2)], "roof": 1.45},
	"xe_dien": {"name": "xe điện", "bike": false, "top": 30, "back": 2.5, "push": 1.75, "brake": 8, "grip": 5.5, "steer": 0.62,
		"axle": [-1.42, 1.42], "track": 0.655, "r": 0.29, "half": Vector3(0.755, 2.05, 2.50), "hips": Vector3(-0.38, 0.92, -1.20), "feet": [Vector3(-0.28, 0.49, -1.72), Vector3(-0.48, 0.49, -1.70)],
		"wheel": 0.20, "lean": -0.02, "stand": Vector3(-1.22, 0, -1.55), "door": false, "box": true, "tilt": -0.75, "climb": 0.16, "cam": 7.6, "sound": "may_xe_dien", "start": "", "horn": "coi_xe_may", "lamps": [Vector3(-0.5, 0.75, -2.5), Vector3(0.5, 0.75, -2.5)], "roof": 2.10},
	"xe_tay_ga": {"name": "xe tay ga", "bike": true, "top": 90, "back": 1.4, "push": 2.84, "brake": 10.5, "grip": 8.0, "steer": 0.62,
		"axle": [-0.635, 0.625], "track": 0.0, "r": 0.26, "half": Vector3(0.24, 1.10, 0.86), "hips": Vector3(0, 0.88, 0.26), "feet": [Vector3(0.10, 0.415, -0.17), Vector3(-0.10, 0.415, -0.17)],
		"grips": Vector3(0.300, 0.19, 0.115), "lean": 0.12, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.6, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.72)], "roof": 1.7},
	"xe_so": {"name": "xe số", "bike": true, "top": 90, "back": 1.4, "push": 2.84, "brake": 10, "grip": 8.0, "steer": 0.62,
		"axle": [-0.645, 0.58], "track": 0.0, "r": 0.29, "half": Vector3(0.24, 1.10, 0.88), "hips": Vector3(0, 0.86, 0.24), "feet": [Vector3(0.21, 0.285, 0.13), Vector3(-0.21, 0.285, 0.13)],
		"grips": Vector3(0.300, 0.16, 0.105), "lean": 0.14, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.6, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.72)], "roof": 1.7},
	"oto_nho": {"name": "ô tô nhỏ", "bike": false, "top": 125, "back": 5.0, "push": 2.87, "brake": 12, "grip": 9.2, "steer": 0.6,
		"axle": [-1.19, 1.19], "track": 0.7, "r": 0.285, "half": Vector3(0.8, 1.5, 1.83), "hips": Vector3(-0.34, 0.53, 0.16), "feet": [Vector3(-0.24, 0.31, -0.74), Vector3(-0.44, 0.31, -0.70)],
		"wheel": 0.185, "lean": -0.24, "stand": Vector3(-1.3, 0, 0.12), "door": true, "cam": 5.8, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.55, 0.62, -1.75), Vector3(0.55, 0.62, -1.75)], "roof": 1.52},
	"oto_taxi": {"name": "taxi điện", "bike": false, "top": 130, "back": 5.0, "push": 3.33, "brake": 12, "grip": 9.2, "steer": 0.58,
		"axle": [-1.3, 1.3], "track": 0.768, "r": 0.33, "half": Vector3(0.885, 1.6, 2.12), "hips": Vector3(-0.37, 0.54, 0.13), "feet": [Vector3(-0.27, 0.32, -0.77), Vector3(-0.47, 0.32, -0.73)],
		"wheel": 0.185, "lean": -0.22, "stand": Vector3(-1.38, 0, 0.12), "door": true, "cam": 6.5, "sound": "may_xe_dien", "start": "", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.7, -2.0), Vector3(0.62, 0.7, -2.0)], "roof": 1.62},
	"oto_ban_tai": {"name": "xe bán tải", "bike": false, "top": 135, "back": 5.0, "push": 2.9, "brake": 11.5, "grip": 8.8, "steer": 0.56,
		"axle": [-1.61, 1.61], "track": 0.79, "r": 0.385, "half": Vector3(0.935, 1.82, 2.62), "hips": Vector3(-0.37, 0.82, 0.03), "feet": [Vector3(-0.27, 0.6, -0.87), Vector3(-0.47, 0.6, -0.83)],
		"wheel": 0.185, "lean": -0.14, "stand": Vector3(-1.44, 0, 0.04), "door": true, "climb": 0.10, "cam": 7.4, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.65, 0.85, -2.5), Vector3(0.65, 0.85, -2.5)], "roof": 1.84},
	"xe_16_cho": {"name": "xe 16 chỗ", "bike": false, "top": 110, "back": 5.0, "push": 2.31, "brake": 11, "grip": 8.2, "steer": 0.56,
		"axle": [-1.86, 1.86], "track": 0.865, "r": 0.335, "half": Vector3(0.985, 2.38, 2.86), "hips": Vector3(-0.46, 0.97, -0.84), "feet": [Vector3(-0.36, 0.67, -1.72), Vector3(-0.56, 0.67, -1.68)],
		"wheel": 0.185, "lean": -0.02, "stand": Vector3(-1.5, 0, -0.8), "door": true, "box": true, "climb": 0.12, "cam": 8.6, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.65, 0.8, -2.75), Vector3(0.65, 0.8, -2.75)], "roof": 2.4},
	"xe_khach": {"name": "xe khách", "bike": false, "top": 90, "back": 3.5, "push": 1.61, "brake": 9.5, "grip": 6.8, "steer": 0.6,
		"axle": [-2.95, 2.95], "track": 1.085, "r": 0.49, "half": Vector3(1.245, 3.35, 5.3), "hips": Vector3(-0.62, 0.96, -3.80), "feet": [Vector3(-0.52, 0.68, -4.62), Vector3(-0.72, 0.68, -4.58)],
		"wheel": 0.22, "lean": -0.02, "stand": Vector3(-1.78, 0, -3.86), "door": true, "box": true, "tilt": -0.80, "climb": 0.26, "cam": 13.5, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.95, 0.75, -5.2), Vector3(0.95, 0.75, -5.2)], "roof": 3.4},
	"xe_buyt_hong": {"name": "xe buýt số 14", "bike": false, "top": 80, "back": 3.0, "push": 1.55, "brake": 9, "grip": 6.6, "steer": 0.62,
		"axle": [-2.15, 2.15], "track": 1.08, "r": 0.46, "half": Vector3(1.22, 3.08, 4.45), "hips": Vector3(-0.6, 1.10, -3.22), "feet": [Vector3(-0.50, 0.795, -4.02), Vector3(-0.70, 0.795, -3.98)],
		"wheel": 0.22, "lean": -0.02, "stand": Vector3(-1.75, 0, -3.28), "door": true, "box": true, "tilt": -0.80, "climb": 0.26, "cam": 12.0, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.92, 0.70, -4.30), Vector3(0.92, 0.70, -4.30)], "roof": 3.18},
	"xe_buyt_kem": {"name": "xe buýt Vườn quốc gia", "bike": false, "top": 90, "back": 3.0, "push": 1.75, "brake": 9.5, "grip": 7.0, "steer": 0.62,
		"axle": [-2.05, 2.05], "track": 0.91, "r": 0.385, "half": Vector3(1.03, 2.72, 3.52), "hips": Vector3(-0.5, 0.99, -1.86), "feet": [Vector3(-0.40, 0.775, -2.66), Vector3(-0.60, 0.775, -2.62)],
		"wheel": 0.19, "lean": -0.02, "stand": Vector3(-1.56, 0, -1.92), "door": true, "box": true, "tilt": -0.80, "climb": 0.26, "cam": 10.0, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.73, 0.70, -3.37), Vector3(0.73, 0.70, -3.37)], "roof": 2.82},
	"xe_buyt_xanh": {"name": "xe buýt điện", "bike": false, "top": 80, "back": 3.0, "push": 1.70, "brake": 9, "grip": 6.6, "steer": 0.62,
		"axle": [-2.65, 2.65], "track": 1.105, "r": 0.48, "half": Vector3(1.245, 3.18, 5.12), "hips": Vector3(-0.62, 1.08, -3.82), "feet": [Vector3(-0.52, 0.775, -4.62), Vector3(-0.72, 0.775, -4.58)],
		"wheel": 0.22, "lean": -0.02, "stand": Vector3(-1.78, 0, -3.88), "door": true, "box": true, "tilt": -0.80, "climb": 0.26, "cam": 13.5, "sound": "may_xe_dien", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.95, 0.70, -4.97), Vector3(0.95, 0.70, -4.97)], "roof": 3.28},
	"xe_tai": {"name": "xe tải nhỏ", "bike": false, "top": 90, "back": 4.0, "push": 1.97, "brake": 10, "grip": 7.2, "steer": 0.58,
		"axle": [-1.36, 1.36], "track": 0.745, "r": 0.335, "half": Vector3(0.89, 2.6, 2.6), "hips": Vector3(-0.42, 1.0, -1.28), "feet": [Vector3(-0.32, 0.74, -2.06), Vector3(-0.52, 0.74, -2.02)],
		"wheel": 0.2, "lean": -0.02, "stand": Vector3(-1.42, 0, -1.36), "door": true, "box": true, "tilt": -0.75, "climb": 0.22, "cam": 8.6, "sound": "may_oto", "start": "de_oto", "horn": "coi_oto", "lamps": [Vector3(-0.62, 0.85, -2.5), Vector3(0.62, 0.85, -2.5)], "roof": 2.65},
	"xe_con_tay": {"name": "xe côn tay", "bike": true, "top": 120, "back": 1.4, "push": 3.79, "brake": 11, "grip": 8.6, "steer": 0.62,
		"axle": [-0.665, 0.625], "track": 0.0, "r": 0.295, "half": Vector3(0.24, 1.1, 0.95), "hips": Vector3(0, 0.9, 0.22), "feet": [Vector3(0.215, 0.37, 0.2), Vector3(-0.215, 0.37, 0.2)],
		"grips": Vector3(0.31, 0.167, 0.099), "lean": -0.02, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.7, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.75)], "roof": 1.7},
	"xe_cao_cao": {"name": "xe cào cào", "bike": true, "top": 105, "back": 1.4, "push": 3.68, "brake": 10, "grip": 8.2, "steer": 0.62,
		"axle": [-0.735, 0.635], "track": 0.0, "r": 0.335, "half": Vector3(0.26, 1.15, 1.02), "hips": Vector3(0, 1.02, 0.2), "feet": [Vector3(0.205, 0.355, 0.16), Vector3(-0.205, 0.355, 0.16)],
		"grips": Vector3(0.355, 0.16, 0.11), "lean": 0.06, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.8, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.75)], "roof": 1.7},
	"xe_ga_co": {"name": "xe ga cổ", "bike": true, "top": 85, "back": 1.4, "push": 2.74, "brake": 10, "grip": 7.8, "steer": 0.62,
		"axle": [-0.63, 0.62], "track": 0.0, "r": 0.25, "half": Vector3(0.24, 1.1, 0.88), "hips": Vector3(0, 0.87, 0.28), "feet": [Vector3(0.1, 0.385, -0.1), Vector3(-0.1, 0.385, -0.1)],
		"grips": Vector3(0.3, 0.15, 0.115), "lean": 0.12, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 4.6, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.7)], "roof": 1.7},
	"xe_ga_lon": {"name": "xe ga phân khối lớn", "bike": true, "top": 110, "back": 1.4, "push": 3.49, "brake": 11.5, "grip": 8.8, "steer": 0.62,
		"axle": [-0.775, 0.735], "track": 0.0, "r": 0.3, "half": Vector3(0.27, 1.15, 1.05), "hips": Vector3(0, 0.91, 0.28), "feet": [Vector3(0.2, 0.39, -0.16), Vector3(-0.2, 0.39, -0.16)],
		"grips": Vector3(0.328, 0.157, 0.148), "lean": 0.12, "stand": Vector3(-0.66, 0, 0.22), "door": false, "cam": 5.0, "sound": "may_xe_may", "start": "de_xe_may", "horn": "coi_xe_may", "lamps": [Vector3(0, 0.95, -0.95)], "roof": 1.7},
	# Xe đạp: "bb" trục giữa, "arm" dài đùi đĩa, "track" của bàn đạp; "cruise" là tốc độ đạp thường, giữ Shift mới tới "top" và tốn thể lực; "toss" m/s đâm mất đà chừng này thì ngã.
	"xe_dap": {"name": "xe đạp", "bike": true, "top": 28, "cruise": 18, "back": 0.8, "push": 1.5, "brake": 5.5, "grip": 6.0, "steer": 0.70,
		"axle": [-0.555, 0.535], "track": 0.0, "r": 0.335, "half": Vector3(0.22, 1.10, 0.88), "hips": Vector3(0, 0.955, 0.285), "feet": [Vector3(0.128, 0.375, 0.02), Vector3(-0.128, 0.375, 0.18)],
		"bb": Vector3(0, 0.285, 0.085), "arm": 0.165, "pedal": 0.128, "rake": 0.35, "toss": 5.5,
		"grips": Vector3(0.290, 0.180, 0.225), "lean": 0.10, "stand": Vector3(-0.62, 0, 0.26), "door": false, "cam": 4.4, "sound": "lip_xe_dap", "start": "", "horn": "chuong_xe_dap", "lamps": [Vector3(0, 0.65, -0.70)], "roof": 1.7},
	"xe_dap_dia_hinh": {"name": "xe đạp địa hình", "bike": true, "top": 38, "cruise": 23, "back": 0.8, "push": 1.8, "brake": 7.0, "grip": 7.0, "steer": 0.70,
		"axle": [-0.560, 0.535], "track": 0.0, "r": 0.340, "half": Vector3(0.24, 1.10, 0.90), "hips": Vector3(0, 0.995, 0.300), "feet": [Vector3(0.128, 0.39, 0.03), Vector3(-0.128, 0.39, 0.20)],
		"bb": Vector3(0, 0.300, 0.100), "arm": 0.17, "pedal": 0.128, "rake": 0.35, "toss": 6.5,
		"grips": Vector3(0.272, 0.108, -0.013), "lean": 0.34, "stand": Vector3(-0.62, 0, 0.26), "door": false, "cam": 4.5, "sound": "lip_xe_dap", "start": "", "horn": "chuong_xe_dap", "lamps": [Vector3(0, 0.99, -0.46)], "roof": 1.7},
}
const BOOST := 1.3 # giữ Shift: đạp hết ga, lên tốc độ nhanh hơn chừng này lần
# Độ mượt khi lái (v71). Số nhỏ hơn là mềm, chậm hơn; số lớn hơn là nhạy, gắt hơn.
const HELM_SLOW := 4.2 # mỗi giây: tốc độ đánh lái khi chạy chậm (1 / số này là số giây đánh hết lái)
const HELM_FAST := 2.2 # như trên ở 100 km/h trở lên, để nhấp phím chỉ lách nhẹ
const HELM_BACK := 3.2 # trả lái về giữa
const HELM_SOFT := 18.0 # tay lái đi theo phím mềm chừng nào (lò xo không lắc): nhỏ hơn thì êm hơn, trễ hơn
const HELM_CURVE := 1.25 # lớn hơn 1: mới chạm phím chỉ nhích lái, giữ phím mới vào sâu
const TURN_IN := 1.2 # cua chậm gắt hơn độ bám gốc chừng này lần
const TURN_FAST := 0.85 # từ 105 km/h: cua thoải hơn cho khỏi chòng chành
const YAW_CAR := 13.0 # thân xe xoay theo tay lái nhanh chừng nào; xe nặng chậm hơn (_yaw_ease)
const YAW_BIKE := 14.0
const PEDAL := 3.0 # mỗi giây: ga vào dần
# Phanh (v110): lực vào dần, nhả dần, sắp dừng thì nhẹ tay. Tỉ lệ nhân với "brake" của từng xe.
const BRAKE_FOOT := 0.6 # phím lùi: phanh thường, ô tô con khoảng 7 m/s²
const BRAKE_HARD := 0.8 # phím phanh gấp: khoảng 9,6 m/s²
const BRAKE_IN := 2.6 # mỗi giây: lực phanh thường vào dần (1 / số này là số giây tới hết lực)
const BRAKE_IN_HARD := 4.5
const BRAKE_OUT := 4.0 # mỗi giây: nhả phanh
const BRAKE_SOFT := 14.0 # làm tròn hai đầu đường lực phanh: nhỏ hơn thì êm hơn, trễ hơn
const BRAKE_END := Vector2(1.0, 2.6) # sắp dừng: lực hãm không quá x + y * tốc độ (m/s²), nhỏ hơn thì dừng êm hơn, dài hơn
const CAM_TURN := 3.6 # camera quay theo xe; nhỏ thì thấy hông xe nhiều hơn lúc cua
const STRIDE := 0.42 # m: chạy nhanh thì chia bước tính để bánh dò mặt đường dày như lúc chạy chậm
const REACH := 2.4 # m: đứng cách thân xe chừng này thì lên được
const RAKE := 0.45 # rad: cổ lái xe máy ngả ra sau
const FOLD := -1.35 # rad: chân chống gập lên
const PARK_LEAN := 0.10 # rad: xe máy dựng chân chống nghiêng trái
const FORD := 0.45 # m: nước ngập quá mức này thì chết máy, xe chìm
# --- Va chạm kiểu GTA V (luật chơi tự đặt, đổi ở đây) ---
const MASS := {"xe_dien": 1100.0, "oto_nho": 950.0, "oto_bon_cua": 1350.0, "oto_gam_cao": 1550.0, "oto_taxi": 1500.0, "oto_ban_tai": 1950.0, "xe_16_cho": 2600.0, "xe_tai": 2500.0, "xe_khach": 9500.0, "xe_buyt_hong": 7800.0, "xe_buyt_kem": 4600.0, "xe_buyt_xanh": 9800.0,
	"xe_so": 105.0, "xe_tay_ga": 115.0, "xe_ga_co": 115.0, "xe_con_tay": 125.0, "xe_cao_cao": 120.0, "xe_ga_lon": 180.0, "xe_dap": 17.0, "xe_dap_dia_hinh": 15.0} # kg
# Xăng (0 tới 100, xe điện là pin). Luật chơi tự đặt: bình đầy đi khoảng 100 km, tăng tốc bằng Shift thì hao hơn.
const FUEL_KM := 1.0 # mỗi km
const FUEL_RUSH := 1.6
const FUEL_IDLE := 0.15 # mỗi phút nổ máy tại chỗ
const FUEL_LOW := 20.0
const THROW_BIKE := 9.0 # m/s (32 km/h) mất đột ngột: người lái xe máy văng khỏi yên
const THROW_CAR := 36.0 # m/s (130 km/h): có thể văng qua kính lái
const CABIN := 7.0 # m/s: ngồi trong ô tô đâm mạnh hơn mức này mới mất máu
const HURT_CAR := 0.03 # lực đau = (lực đâm - CABIN)^2 x số này, rồi Vitals.knock() ghìm lại: cả vụ không quá 45 máu
const HURT_BIKE := 0.04 # như trên, tính từ 4 m/s, cho người văng khỏi xe máy hoặc bị xe tông
const BAIL := 5.0 # m/s: nhanh hơn mức này, bấm phím xe lần nữa là nhảy ra
# Bốc đầu xe máy (v97). Luật chơi tự đặt: vừa chạy vừa giữ phím "boc_dau" cùng ga thì đầu xe nhấc lên và tự giữ thăng bằng; giữ thêm Shift thì ngửa dần, quá đà là lật ngửa.
const LIFT := 0.74 # rad (42 độ): góc giữ thăng bằng của xe khỏe trung bình
const LIFT_FROM := 2.2 # m/s (8 km/h): chậm hơn thì không bốc được
const LIFT_FLIP := 1.24 # rad (71 độ): ngửa quá mức này là lật
const LIFT_WARN := 0.98
const CADENCE := 9.2 # rad/s (88 vòng/phút): xe đạp guồng chân nhanh nhất, nhanh hơn nữa thì coi như đã sang líp nhỏ
const DROOP := 0.12 # m: phuộc giãn thêm được chừng này trước khi bánh rời đất

var kind := "xe_tay_ga"
var spec := {}
var paint: Variant
var terrain: IslandTerrain
var sea_level := -0.25
var home := Transform3D.IDENTITY
var rider: Player
var guests: Array[BackSeat] = [] # người ngồi hàng ghế sau
var state := PARKED
var fuel := 100.0 # % bình xăng, xe điện là % pin
var speed := 0.0 # m/s dọc thân, dương là tới
var braking := false
var grounded := true
var settled := false # đã đặt bánh đúng mặt đất
var lights_on := false
var said := ""
var bumps := 0
var away := 0.0 # giây bị bỏ lại xa người chơi
var _said_until := 0.0
var _clock := 0.0
var _u := 0.0 # tiến độ lên/xuống xe 0..1
var _path: Array = []
var _exit := Vector3.INF
var _stand := Transform3D.IDENTITY # chỗ người đứng lúc bắt đầu bước lên / lúc xuống xong
var _wants_out := false
var _helm := 0.0 # tay lái đã làm mượt -1..1
var _helm_v := 0.0
var _hands := 0.0 # tay lái trước khi làm mềm hai đầu
var _pedal := 0.0 # ga, phanh chân đã làm mượt -1..1
var _press := 0.0 # chân phanh 0..1, vào dần, nhả dần
var _hard_foot := 0.0 # 0: lực phanh thường, 1: lực phanh gấp; đổi dần khi chuyển phím
var _bite := 0.0 # lực phanh thật 0..1, đi theo _press đã làm tròn
var _cam_yaw := INF
var _spin := 0.0 # rad/s quay thân
var _pitch := 0.0
var _roll := 0.0
var _fall := 0.0
var slip := 0.0 # m/s trượt ngang, dương sang phải
var twist := 0.0 # rad/s xoay do va chạm, do trượt đuôi
var squeal := 0.0 # 0..1: lốp rít
var hand := false # đang kéo phanh tay
var damage: VehicleDamage # null: xe còn nguyên
var loose: RigidBody3D # xe đang bay, lật, lăn tự do theo vật lý
var fallen := false # nằm đổ, chưa dựng dậy
var sunk := false
var wrecked := 0.0 # giây từ lúc hỏng hẳn, chìm
var road_dist: Callable # khoảng cách tới mép đường: ngoài đường thì lốp bám kém hơn
var _rough := 0.0
var _rear := 0.0 # đuôi xe mất bám 0..1
var _ride := 0.0 # độ cao thân nếu thả rơi tự do, để biết lúc nào xe bay khỏi đỉnh dốc
var _ride_v := 0.0
var _hard := -9.0 # lúc và độ mạnh của cú đâm gần nhất, để một cú không tính nhiều lần
var _hard_dv := 0.0
var _jolt := Vector2.ZERO # thân xe chúi, nghiêng vì cú đâm
var _loose_v := Vector3.ZERO
var _loose_t := 0.0
var _quiet := 0.0
var _hull_col: CollisionShape3D
var _wet := 0.0
var _dark_lamps := {}
var _step := 0.0 # bậc cao nhất trước bánh ở chỗ đang đứng
var _bank := 0.0
var _dive := 0.0
var _bank_v := 0.0
var _dive_v := 0.0
var _hop := 0.0 # nhún
var _hop_v := 0.0
var _prop := 1.0 # chân chống: 1 dựng, 0 gập
var _door := 0.0
var _turned := 0.0 # góc bánh xe đã quay
var _was := Transform3D.IDENTITY
var _now := Transform3D.IDENTITY
var _shell: Node3D
var _parts := {}
var _rest := {}
var _lamps: Array[SpotLight3D] = []
var _front_lights: Array = []
var _rear_lights: Array = []
var _tail_level := -1
var _pose: RidePose
var _old_cam := 6.0
var _foot_down := 0.0
var _played := {}
var pull_up := false # đang giữ phím bốc đầu
var lift := 0.0 # rad: đầu xe nhấc lên quanh bánh sau
var _lift_v := 0.0
var _lift_was := 0.0
var _lift_t := 0.0 # giây và mét của lần bốc đầu này
var _lift_m := 0.0
var _crank := 0.0 # rad: đùi đĩa xe đạp
var _cadence := 0.0
var straining := false # người đạp xe đang rút, tốn thể lực
var _effort := 0.0 # 0 ngồi đạp, 1 nhổm khỏi yên đạp nước rút
var hat_colour := Color("e6e6e2") # mũ bảo hiểm để sẵn trên gương phải (xe máy)
var _spare: MeshInstance3D
var remote := false # người chơi khác đang lái (scripts/net/cars.gd): máy này chỉ vẽ, không tính vật lý
var horns := 0 # số lần đã bấm còi


func launch(which: String, colour: Variant, at: Transform3D) -> void:
	kind = which
	spec = KINDS[which]
	paint = colour
	home = at
	transform = at
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	safe_margin = 0.02
	process_priority = -5 # người và camera tính sau xe
	_shell = VehicleModels.make(which, colour)
	_shell.top_level = true
	add_child(_shell)
	for n: String in ["than", "cua", "cua_sau_t", "cua_sau_p", "volang", "co_lai", "chan_chong", "banh_truoc_t", "banh_truoc_p", "banh_sau_t", "banh_sau_p", "banh_truoc_g", "banh_sau_g", "dui_dia", "ban_dap_p", "ban_dap_t"]:
		var part := _shell.find_child(n, true, false) as Node3D
		if part:
			_parts[n] = part
			_rest[n] = part.transform
	VehicleModels.add_far(_shell, which, colour, spec.bike, 170.0 if spec.bike else 260.0)
	for mi: MeshInstance3D in _shell.find_children("*", "MeshInstance3D", true, false):
		if mi.name in ["volang", "chan_chong"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_front_lights = VehicleModels.lights_of(_shell, "den_truoc")
	_rear_lights = VehicleModels.lights_of(_shell, "den_sau")
	_hull_col = _hull()
	add_child(_hull_col)
	_now = at
	_was = at
	_prop = 1.0
	_draw(1.0)
	_asleep(true)


## Khối va chạm: đáy cao hơn mặt đường 0,36 m để leo gờ, dốc; vát ở mũi, đuôi và nóc.
func _hull() -> CollisionShape3D:
	var h: Vector3 = spec.half
	var pts := PackedVector3Array()
	var rows := [[0.36, 0.80, 0.93], [0.62, 1.0, 1.0], [0.95, 1.0, 0.98], [h.y, 0.78, 0.55 if not spec.bike else 0.6]]
	if spec.has("box"):
		rows = [[0.36, 0.85, 0.93], [0.62, 1.0, 1.0], [1.0, 1.0, 0.98], [h.y, 0.98, 0.86]]
	for r: Array in rows:
		for z: float in [-1.0, 1.0]:
			for x: float in [-1.0, 1.0]:
				pts.append(Vector3(x * h.x * float(r[1]), r[0], z * h.z * float(r[2]) * 0.86))
				pts.append(Vector3(x * h.x * float(r[1]) * 0.72, r[0], z * h.z * float(r[2])))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	return col


func forward() -> Vector3:
	return -global_basis.z


## Xe đạp: không máy, không xăng, không bắt buộc đội mũ.
func pedalled() -> bool:
	return spec.has("bb")


## Xe bốc đầu được: mọi xe máy.
func can_lift() -> bool:
	return spec.bike and not pedalled()


func title() -> String:
	return spec.name


func say(text: String, seconds: float) -> void:
	said = text
	_said_until = _clock + seconds


func _asleep(on: bool) -> void:
	set_physics_process(not on and not remote)
	set_process(not on and not remote)


# ---------- lên, xuống xe ----------

## Khoảng cách từ điểm tới hộp thân xe, tính theo mặt bằng.
func gap(p: Vector3) -> float:
	var h: Vector3 = spec.half
	if fallen: # xe đổ: tính theo khoảng cách tới tâm xe
		return maxf(p.distance_to(global_transform * Vector3(0, h.y * 0.4, 0)) - h.z * 0.75 - 0.3, 0.0)
	var q := to_local(p)
	if absf(q.y) > 2.2:
		return INF
	return Vector2(maxf(absf(q.x) - h.x, 0.0), maxf(absf(q.z) - h.z, 0.0)).length()


func board(p: Player) -> void:
	if remote or rider or state != PARKED or loose or sunk or ruined():
		return
	if fallen:
		stand_up()
	speed = 0.0
	slip = 0.0
	twist = 0.0
	settle()
	rider = p
	_cam_yaw = INF
	p.riding = self
	SafetyGear.of(p).attach(self)
	add_collision_exception_with(p)
	p.velocity = Vector3.ZERO
	p.swimming = false
	_old_cam = p.cam_distance
	_wants_out = false
	_played.clear()
	if _pose == null:
		_pose = RidePose.new()
	var sk: Skeleton3D = p._body.find_children("*", "Skeleton3D", true, false)[0]
	if _pose.get_parent() != sk:
		sk.add_child(_pose)
		sk.move_child(_pose, 0) # tính trước, để tay cầm đồ ăn (ArmPose) chồng lên sau
	_u = 0.0
	away = 0.0
	_path = _way_round(p.global_position)
	state = COMING
	_asleep(false)
	if damage == null: # nắn sẵn lưới vỏ xe, để cú đâm đầu tiên không khựng hình
		_hurt_kit()
	damage.ready_mesh()


## Đường đi bộ vòng quanh đầu (đuôi) xe tới chỗ đứng bên trái.
func _way_round(from: Vector3, goal: Vector3 = spec.stand, skip: Array[RID] = [get_rid(), rider.get_rid()]) -> Array:
	var h: Vector3 = spec.half
	var q := to_local(from)
	var out := []
	var flip := Vector3(-1 if goal.x > 0.0 else 1, 1, 1) # cửa bên phải: tính như bên trái rồi lật lại
	q *= flip
	goal *= flip
	if q.x > -h.x and absf(q.z) < h.z + 0.4 or q.x > h.x * 0.5:
		var s := -1.0 if q.z < goal.z else 1.0
		if q.x > h.x * 0.5:
			out.append(Vector3(h.x + 0.5, 0, s * (h.z + 0.45)))
		out.append(Vector3(-h.x - 0.45, 0, s * (h.z + 0.45)))
	out.append(goal)
	var last := from + Vector3.UP * 0.9
	var path := []
	for v: Vector3 in out:
		var w := to_global(v * flip)
		w.y = _floor_at(w)
		var ray := PhysicsRayQueryParameters3D.create(last, w + Vector3.UP * 0.9, 1, skip)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return [_ground_point(goal * flip)] # vướng tường: tới thẳng cửa
		path.append(w)
		last = w + Vector3.UP * 0.9
	return path


func _ground_point(v: Vector3) -> Vector3:
	var w := to_global(v)
	w.y = _floor_at(w)
	return w


func _floor_at(w: Vector3) -> float:
	var g := _ray(w, 1.0, 1.6)
	return g if is_finite(g) else global_position.y


func leave() -> void:
	if state == DRIVING and (loose or sunk):
		_climb_out()
		return
	match state:
		COMING, ENTERING:
			if state == COMING:
				release()
		DRIVING:
			if _wants_out and planar().length() > BAIL: # bấm lần nữa: nhảy khỏi xe đang chạy
				bail_out()
			elif absf(speed) > 1.2:
				_wants_out = true
				say("Đang dừng xe để xuống" + ("" if absf(speed) < BAIL else ". Bấm %s lần nữa để nhảy ra" % Keys.text("xe")), 2.5)
			else:
				_step_out()


func _step_out() -> void:
	_wants_out = false
	var spot := exit_spot()
	if spot == Vector3.INF:
		say("Chỗ này chật quá, không mở được cửa. Nhích xe ra một chút", 3.0)
		return
	if not rider.gear.off(): # tháo dây, treo mũ lại lên gương rồi mới xuống
		_wants_out = true
		speed = 0.0
		rider.gear.start(false)
		return
	speed = 0.0
	_exit = spot
	_stand = Transform3D(Basis(Vector3.UP, _yaw()), spot)
	_u = 0.0
	_played.clear()
	state = LEAVING


## Chỗ đứng trống gần cửa nhất: bên trái, bên phải, rồi sau và trước xe.
func exit_spot() -> Vector3:
	var h: Vector3 = spec.half
	var s: Vector3 = spec.stand
	var skip: Array[RID] = [get_rid()]
	if rider:
		skip.append(rider.get_rid())
	for v: Vector3 in [s, s + Vector3(0, 0, 0.9), s - Vector3(0, 0, 0.9), s + Vector3(-0.5, 0, 0), Vector3(-s.x, 0, s.z), Vector3(-s.x, 0, s.z + 0.9), Vector3(-s.x + 0.5, 0, s.z - 0.8), Vector3(0, 0, h.z + 0.55), Vector3(0, 0, -h.z - 0.55), Vector3(-h.x - 0.6, 0, h.z + 0.6), Vector3(h.x + 0.6, 0, h.z + 0.6)]:
		var spot := free_spot(v, skip)
		if spot != Vector3.INF:
			return spot
	return Vector3.INF


## Điểm `v` (hệ xe) đủ chỗ cho một người đứng thì trả về chỗ đặt chân, không thì INF.
func free_spot(v: Vector3, skip: Array[RID]) -> Vector3:
	var w := to_global(v)
	var g := _ray(w, 1.0, 2.0)
	if not is_finite(g) or absf(g - global_position.y) > 1.3 or g < _water(w) - 0.9:
		return Vector3.INF
	var o := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.30
	body.height = 1.7
	o.shape = body
	o.transform = Transform3D(Basis.IDENTITY, Vector3(w.x, g + 0.95, w.z))
	o.exclude = skip
	if get_world_3d().direct_space_state.intersect_shape(o, 1).is_empty():
		return Vector3(w.x, g + 0.03, w.z)
	return Vector3.INF


# ---------- hàng ghế sau (scripts/back_seat.gd) ----------

## Ghế sau còn trống, -1 nếu hết. `near`: ưu tiên ghế gần điểm này.
func free_seat(near := Vector3.INF) -> int:
	var best := -1
	var far := INF
	var all := BackSeat.places(kind)
	for i in all.size():
		if guests.any(func(g: BackSeat) -> bool: return g.seat == i) or _seat_taken(all[i]):
			continue
		var d := 0.0 if near == Vector3.INF else to_global(BackSeat.gate(kind, i, BackSeat.sides(kind, i)[0])).distance_to(near)
		if d < far - 0.01:
			far = d
			best = i
	return best


func _seat_taken(_at: Vector3) -> bool:
	return false


func free_seats() -> int:
	return BackSeat.places(kind).filter(func(p: Vector3) -> bool: return not _seat_taken(p)).size() - guests.size()


## Người chơi hoặc NPC lên ghế sau. `walk_in`: đi tới, mở cửa, ngồi vào; false thì ngồi ngay. Trả về null nếu không lên được.
func take_guest(who: Node3D, walk_in := true) -> BackSeat:
	if sunk or loose or fallen or ruined():
		return null
	var i := free_seat(who.global_position)
	if i < 0:
		return null
	if not (self is TrafficCar):
		settle()
	var g := BackSeat.new()
	guests.append(g)
	add_child(g)
	g.board(self, who, i, walk_in)
	return g


func _guest(body: Node3D) -> BackSeat:
	for g in guests:
		if g.body == body:
			return g
	return null


## Cho một NPC (Brawler, hoặc nút có Skeleton3D, AnimationPlayer của nhân vật, mặt nhìn về -Z) lên ghế sau còn trống. Trả về false nếu hết ghế.
## Xong thì phát tín hiệu guest_seated. Lúc ngồi, vị trí của `body` do xe đặt mỗi khung hình.
func seat_npc(body: Node3D, walk_in := true) -> bool:
	return _guest(body) == null and take_guest(body, walk_in) != null


func npc_seated(body: Node3D) -> bool:
	var g := _guest(body)
	return g != null and g.seated()


## NPC tự mở cửa bước xuống khi xe đã dừng; xong thì phát guest_left, `body` đứng cạnh xe.
func let_off(body: Node3D) -> void:
	var g := _guest(body)
	if g:
		g.leave()


## Gỡ NPC khỏi ghế ngay lập tức, trả về chỗ đứng cạnh xe (và đặt `body` ở đó).
func unseat_npc(body: Node3D) -> Vector3:
	var g := _guest(body)
	if g:
		g._scramble()
	return body.global_position


func drop_guests() -> void:
	for g: BackSeat in guests.duplicate():
		g._scramble()


## Thả người lái ngay tại chỗ (dịch chuyển nhanh, chuyển sang bay, ngất).
func release() -> void:
	if rider == null:
		return
	var p := rider
	if p.gear:
		p.gear.detach()
	rider = null
	_door = 0.0 if state == ENTERING else _door
	p.riding = null
	remove_collision_exception_with(p)
	hand = false
	p.cam_distance = _old_cam
	p.camera.fov = Settings.number("goc_nhin")
	p.velocity = Vector3.ZERO
	var yaw := p._body.global_rotation.y
	p._body.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	if _pose:
		_pose.w_hips = 0.0
		_pose.w_feet = [0.0, 0.0]
		_pose.w_hands = [0.0, 0.0]
	p._play("dung", 0.2)
	state = PARKED
	_wants_out = false
	braking = false
	set_lights(false)


func _yaw() -> float:
	var f := forward()
	return atan2(-f.x, -f.z)


# ---------- văng, nhảy, dựng xe ----------

func ruined() -> bool:
	return damage != null and damage.burnt


func _hurt_kit() -> void:
	damage = VehicleDamage.new()
	damage.setup(self)
	_shell.add_child(damage)


## Vận tốc trên mặt bằng (hệ bản đồ), kể cả phần trượt ngang.
func planar() -> Vector3:
	if loose:
		return loose.linear_velocity
	var f := forward()
	f.y = 0.0
	f = f.normalized()
	return f * speed + f.cross(Vector3.UP) * slip


func _put(v: Vector3) -> void:
	var f := forward()
	f.y = 0.0
	f = f.normalized()
	speed = v.dot(f)
	slip = v.dot(f.cross(Vector3.UP))


## Người lái bị hất ra khỏi xe với vận tốc `vel`.
func throw_rider(vel: Vector3) -> void:
	if rider == null:
		return
	var p := rider
	var seat := _shell.global_transform * Vector3((spec.hips as Vector3).x, 0.1, (spec.hips as Vector3).z)
	p.ragdoll.stop()
	release()
	p.global_position = seat
	p.fall_down(vel, self)


## Nhảy khỏi xe đang chạy: người lăn theo đà, xe chạy tiếp rồi mới dừng.
func bail_out() -> void:
	var side := -global_basis.x
	side.y = 0.0
	throw_rider(planar() * 0.85 + side.normalized() * 3.2 + Vector3.UP * 1.6)


## Chui ra khỏi xe đang lật hoặc đang chìm.
func _climb_out() -> void:
	var p := rider
	if loose and loose.linear_velocity.length() > 4.0:
		bail_out()
		return
	var yaw := Basis(Vector3.UP, _yaw())
	var water := _water(global_position)
	var h: Vector3 = spec.half
	release()
	for v: Vector3 in [Vector3(-h.x - 0.8, 0, 0), Vector3(h.x + 0.8, 0, 0), Vector3(0, 0, h.z + 0.8), Vector3(0, 0, -h.z - 0.8), Vector3(-h.x - 1.6, 0, 0), Vector3(h.x + 1.6, 0, 0), Vector3(0, h.y + 0.4, 0)]:
		var w := global_position + yaw * v
		var g := _ray(w, 1.6, 3.5)
		w.y = maxf(g if is_finite(g) else global_position.y, water - 0.9 if sunk or global_position.y < water else -INF) + 0.05
		if not p.test_move(Transform3D(Basis.IDENTITY, w), Vector3.ZERO):
			p.global_position = w
			return
	p.global_position = global_position + Vector3.UP * (h.y + 0.6)


## Dựng xe đổ dậy trên bánh, giữ hướng đầu xe.
func stand_up() -> void:
	if loose:
		_drop_loose()
	fallen = false
	var f := forward()
	if Vector2(f.x, f.z).length() < 0.2:
		f = global_basis.y
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.z)), global_position + Vector3.UP * 0.1)
	_pitch = 0.0
	_roll = 0.0
	_bank = 0.0
	_jolt = Vector2.ZERO
	settled = false
	speed = 0.0
	slip = 0.0
	twist = 0.0
	settle()


## Thả xe cho vật lý tự do: bay, lộn, lăn. Tự về lại bánh khi đáp xuống đứng, hoặc nằm lại nếu lật.
func let_go(vel: Vector3, spin: Vector3) -> void:
	if loose or sunk or not is_inside_tree():
		return
	var h: Vector3 = spec.half
	loose = RigidBody3D.new()
	loose.mass = MASS[kind]
	loose.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	loose.center_of_mass = Vector3(0, h.y * (0.36 if not spec.bike else 0.42), 0)
	loose.continuous_cd = true
	loose.angular_damp = 0.25
	var pm := PhysicsMaterial.new()
	pm.friction = 0.55
	pm.bounce = 0.12
	loose.physics_material_override = pm
	var c := CollisionShape3D.new()
	c.shape = _hull_col.shape
	loose.add_child(c)
	for z: float in spec.axle:
		for x: float in ([-1.0, 1.0] if not spec.bike else [0.0]):
			var w := CollisionShape3D.new()
			w.shape = SphereShape3D.new()
			(w.shape as SphereShape3D).radius = spec.r
			w.position = Vector3(x * float(spec.track), spec.r, z)
			loose.add_child(w)
	get_parent().add_child(loose)
	loose.global_transform = global_transform.orthonormalized()
	loose.add_collision_exception_with(self)
	if rider:
		loose.add_collision_exception_with(rider)
	loose.can_sleep = false
	lift = 0.0
	_lift_v = 0.0
	loose.linear_velocity = vel
	loose.angular_velocity = spin.limit_length(7.0)
	_hull_col.disabled = true
	_loose_v = vel
	_loose_t = 0.0
	_quiet = 0.0
	fallen = true
	settled = true
	_jolt = Vector2.ZERO
	_asleep(false)


func _drop_loose() -> void:
	if loose:
		loose.queue_free()
		loose = null
	_hull_col.disabled = false


func _loose_step(delta: float, gas: float, helm: float) -> void:
	_loose_t += delta
	global_transform = loose.global_transform
	var v := loose.linear_velocity
	var h: Vector3 = spec.half
	var jump := v - _loose_v - Vector3.DOWN * 9.8 * delta
	if jump.length() > 2.5 and _loose_t > 0.05: # vừa đập vào đất, tường
		var n := jump.normalized()
		var at := global_transform * (Vector3(0, h.y * 0.45, 0) - (global_basis.inverse() * n) * Vector3(h.x, h.y * 0.45, h.z))
		crash(jump.length() * 0.8, at, n)
		if loose == null: # nổ hoặc được đặt lại giữa chừng
			return
	_loose_v = v
	speed = v.dot(forward())
	slip = 0.0
	squeal = 0.0
	var up := global_basis.y
	var spin := loose.angular_velocity
	if rider and state == DRIVING and not spec.bike: # xoay thân trên không, lắc cho xe lật lại (A/D, W/S)
		var heave := 13.0 if v.length() < 3.0 else 5.0
		if spin.length() < 2.6:
			loose.apply_torque((global_basis.z * -helm * heave + global_basis.x * -gas * heave * 0.6) * loose.mass)
		if v.length() < 1.5 and up.y < 0.4:
			say("Xe lật. Giữ %s hoặc %s để lật lại, %s để chui ra" % [Keys.text("move_left"), Keys.text("move_right"), Keys.text("xe")], 1.0)
	_turned = fposmod(_turned + speed * delta / float(spec.r), TAU * 20.0)
	var water := _water(global_position)
	if global_position.y < water - FORD and _deep(global_position, water):
		_put_down()
		_drown()
		return
	if terrain and global_position.y < terrain.height_at(global_position.x, global_position.z) - 8.0 and not _under_cover():
		_drop_loose()
		global_position.y = terrain.surface_at(global_position.x, global_position.z) + 0.2
		stand_up()
		return
	var calm := v.length() < 0.35 and spin.length() < 0.35
	_quiet = _quiet + delta if calm else 0.0
	if not spec.bike and up.y > 0.80 and _loose_t > 0.35 and absf(spin.dot(global_basis.z)) < 1.6 and absf(v.y) < 3.0 + absf(speed) * 0.5 and not ruined():
		if is_finite(_ray(global_transform * Vector3(0, 0, spec.axle[0]), 0.5, 0.35)) and is_finite(_ray(global_transform * Vector3(0, 0, spec.axle[1]), 0.5, 0.35)):
			_put_down()
			return
	if _quiet > 0.7 and not (rider and state == DRIVING) or _loose_t > 25.0 and rider == null:
		_drop_loose()
		speed = 0.0
		fallen = global_basis.y.y < 0.9 or ruined()
		if not fallen:
			settled = false
			settle()
		_now = global_transform


## Từ vật rơi tự do trở lại xe chạy trên bốn bánh, giữ nguyên đà.
func _put_down() -> void:
	var v := loose.linear_velocity
	var spin := loose.angular_velocity.y
	var e := global_basis.orthonormalized()
	_drop_loose()
	fallen = false
	var f := -e.z
	_pitch = asin(clampf(f.y, -1.0, 1.0))
	_roll = asin(clampf(e.x.y, -1.0, 1.0))
	_put(Vector3(v.x, 0, v.z))
	twist = clampf(spin, -4.0, 4.0)
	_fall = minf(v.y, 0.0)
	_ride = global_position.y
	_ride_v = 0.0
	grounded = false


# ---------- đâm, hỏng, nổ, chìm ----------

## Bị vật khác hất: `dv` là vận tốc nhận thêm.
func shove(dv: Vector3, at: Vector3) -> void:
	if sunk or remote:
		return
	if not settled and not settle():
		return
	_asleep(false)
	if loose:
		loose.apply_impulse(dv * loose.mass, at - loose.global_position)
		return
	var n := dv.normalized()
	if fallen or (spec.bike and dv.length() > 3.0):
		if state == DRIVING:
			var who := rider
			throw_rider(planar() + dv * 0.8 + Vector3.UP * 2.0)
			who.padded = 0.35
			if who.vitals:
				who.vitals.knock(body_blow(dv.length()))
		elif rider:
			release()
		let_go(planar() + dv + Vector3.UP * minf(dv.length() * 0.12, 2.0), (at - global_position).cross(dv) * 0.5 + Vector3.UP.cross(n) * dv.length() * 0.3)
		crash(dv.length(), at, n)
		return
	var arm := at - global_position
	arm.y = 0.0
	var h: Vector3 = spec.half
	twist = clampf(twist + arm.cross(dv).y / ((h.x * h.x + h.z * h.z) / 3.0) * 0.6, -4.5, 4.5)
	_put(planar() + dv)
	crash(dv.length(), at, n)


## Mất đột ngột `dv` m/s: tính hỏng, tiếng, rung, văng người.
func crash(dv: float, at: Vector3, n: Vector3) -> void:
	if dv < 1.8:
		return
	_bump(dv)
	if _clock - _hard < 0.3: # cùng một cú: chỉ tính phần mạnh hơn
		if dv <= _hard_dv * 1.15:
			return
	_hard = _clock
	_hard_dv = dv
	if dv > VehicleDamage.SOFT:
		if damage == null:
			_hurt_kit()
		damage.hit(dv, at, n)
		Smash.sparks(at, n + Vector3.UP * 0.4, dv / 20.0)
		if dv > 7.0:
			Smash.dust(at, clampf(dv / 25.0, 0.2, 1.2))
		var local := global_basis.inverse() * n
		_jolt += Vector2(local.z, -local.x) * clampf(dv * 0.006, 0.0, 0.11) * (1.0 if not spec.bike else 0.0)
	for g: BackSeat in guests.duplicate():
		g.jolt(dv, n)
	if rider == null or state != DRIVING:
		return
	var p := rider
	p.shake(clampf(dv * 0.035, 0.05, 1.0))
	if spec.bike:
		if dv > float(spec.get("toss", THROW_BIKE)):
			_throw_from_bike(dv, n)
		return
	var belted := p.gear != null and p.gear.belted() # có thắt dây thì không văng qua kính, đau nhẹ hơn
	if not belted and dv > THROW_CAR and n.dot(-forward()) > 0.7 and randf() < 0.3 and not spec.has("box"): # hiếm, như GTA V
		var v := forward() * dv * 0.75 + Vector3.UP * 2.5
		damage.glass = 2
		break_glass(2)
		throw_rider(v)
		if p.vitals:
			p.vitals.knock(pow(dv - CABIN, 2.0) * HURT_CAR)
	elif dv > CABIN and p.vitals:
		p.vitals.knock(pow(dv - CABIN, 2.0) * HURT_CAR * (SafetyGear.SPARE_BELT if belted else 1.0))


## Vừa tông một người đi đường ở `at`: xe mất chút đà theo khối lượng, xe máy chậm hẳn và loạng choạng. Xe không hỏng.
func struck_person(at: Vector3, share := 1.0) -> void:
	var v := planar()
	var kg := 60.0 * share
	var lost := kg / (float(MASS[kind]) + (70.0 if rider else 0.0) + kg)
	Sounds.play("dam_trung", "DongCo", clampf(v.length() / 14.0, 0.4, 1.0), randf_range(0.7, 0.85))
	if rider and state == DRIVING:
		rider.shake(clampf(v.length() * 0.02, 0.05, 0.4))
	if loose:
		return
	_bump(clampf(v.length() * 0.25, 1.0, 5.0))
	_put(v * (1.0 - lost))
	if spec.bike:
		twist = clampf(twist + (1.0 if to_local(at).x < 0.0 else -1.0) * clampf(v.length() * lost * 0.2, 0.1, 0.8), -4.5, 4.5)
		if rider and state == DRIVING and v.length() * lost > float(spec.get("toss", THROW_BIKE)) * 0.6: # tông thẳng ở tốc độ cao thì chính mình cũng ngã
			_throw_from_bike(v.length() * lost, -v.normalized())


## Máu mất khi thân người chịu thẳng cú va `dv` m/s: nhẹ thì xước, mạnh thì nặng dần theo bình phương lực đâm.
static func body_blow(dv: float) -> float:
	return 1.0 + pow(maxf(dv - 4.0, 0.0), 2.0) * HURT_BIKE


## Đà của người lái lúc đâm = đà xe trước khi mất `dv`, nên người bay tiếp về phía vật cản, vượt qua đầu xe.
func _throw_from_bike(dv: float, n: Vector3) -> void:
	var on := planar() - n * dv # vận tốc trước cú đâm
	on.y = 0.0
	var who := rider
	throw_rider(on.limit_length(45.0) * 0.8 + Vector3.UP * clampf(dv * 0.22, 1.6, 5.5))
	if who.vitals: # va vào ghi đông, đầu xe trước khi bay đi
		who.vitals.knock(body_blow(dv) * (SafetyGear.SPARE_HELMET if who.gear and who.gear.helmeted() else 1.0))
	who.padded = 0.35
	var side := 1.0 if randf() < 0.5 else -1.0
	if loose == null:
		let_go(planar() * 0.7 + n * dv * 0.15 + Vector3.UP * clampf(dv * 0.10, 0.5, 2.6), global_basis.x * -clampf(dv * 0.16, 0.6, 4.0) + global_basis.z * side * 2.2 + Vector3.UP * twist)


## Va vào vật cản theo xung lực: nảy nhẹ, mất đà theo hướng đâm, lệch tâm thì xe xoay.
func _strike(at: Vector3, n: Vector3, other: Object, hit: KinematicCollision3D) -> void:
	var vel := planar()
	var into := -vel.dot(n)
	var share := 1.0
	var car := other as Vehicle
	var body := other as RigidBody3D
	var mine: float = MASS[kind]
	if car:
		into = (car.planar() - vel).dot(n)
		share = float(MASS[car.kind]) / (mine + float(MASS[car.kind]))
	elif body:
		share = body.mass / (mine + body.mass)
	elif hit and into > 0.0:
		var kg := Smash.strike(hit, vel)
		if kg > 0.0: # cột đèn gãy, xe trang trí văng: chỉ mất một phần đà
			share = kg / (mine + kg)
	_gave = share < 0.999
	if into <= 0.05:
		return
	var h: Vector3 = spec.half
	var k2 := (h.x * h.x + h.z * h.z) / 3.0
	var arm := at - global_position
	arm.y = 0.0
	var c := arm.cross(n).y
	var j := (1.0 + (0.18 if into > 2.5 else 0.0)) * into * share / (1.0 + c * c / k2)
	vel += n * j
	var flat := vel - n * vel.dot(n)
	vel -= flat.limit_length(0.22 * j)
	if into > 1.5:
		twist = clampf(twist + c * j / k2 * 0.75, -4.5, 4.5)
	var rolling: bool = absf(slip) > 6.5 and into * share > 6.0 and not spec.bike
	_put(vel)
	if car and into > 1.0:
		car.shove(-n * j * mine / float(MASS[car.kind]), at)
	elif body:
		body.apply_impulse(-n * j * mine, at - body.global_position)
	crash(into * share, at, n)
	if rolling and loose == null and state in [PARKED, DRIVING]: # trượt ngang vấp phải vật cản: lật
		let_go(vel + Vector3.UP * minf(into * 0.22, 3.5), Vector3.UP.cross(-n) * minf(into * 0.38, 5.0))


func blasted(way: Vector3, k: float) -> void:
	if remote:
		return
	if not settled and not settle():
		return
	if damage == null:
		_hurt_kit()
	var push := way * (3.0 + 9.0 * k) + Vector3.UP * 5.0 * k
	if k > 0.35 or spec.bike:
		if rider and state == DRIVING and spec.bike:
			throw_rider(push)
		elif rider and state != DRIVING:
			release()
		if loose == null:
			let_go(planar() + push * (1.0 if spec.bike else 0.6), Vector3.UP.cross(way) * 4.0 * k)
	else:
		shove(way * 3.0 * k, global_position)
	damage.hit(6.0 + 22.0 * k, global_transform * (global_basis.inverse() * -way * (spec.half as Vector3)), way)
	if k > 0.6 and not damage.burning and not ruined():
		damage.ignite()
	if rider and rider.vitals:
		rider.vitals.hurt(45.0 * k)


## Xe nổ: người còn ngồi trong thì không sống nổi, xác xe cháy đen bị hất tung.
func explode() -> void:
	var at := global_position + Vector3.UP * 0.5
	if rider:
		var p := rider
		if state == DRIVING:
			throw_rider(planar() + Vector3(randf_range(-3, 3), 7.0, randf_range(-3, 3)))
		else:
			release()
		p.shake(1.0)
		if p.vitals:
			p.vitals.hurt(200.0)
	for g: BackSeat in guests.duplicate():
		var p := g.player
		g.thrown(planar() + Vector3(randf_range(-3, 3), 7.0, randf_range(-3, 3)))
		if p and p.vitals:
			p.vitals.hurt(200.0)
	show_hat(false)
	set_lights(false)
	for mi: MeshInstance3D in _shell.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, VehicleModels.char_coal(mi.mesh.surface_get_material(i).resource_name == "kinh"))
	Smash.explosion(at, self)
	if not spec.bike:
		for n: String in ["cua", "banh_truoc_t"]:
			if _parts.has(n) and not damage.lost.has(n):
				damage.drop(n, Vector3(randf_range(-5, 5), 6.0, randf_range(-4, 4)))
	if loose:
		loose.linear_velocity += Vector3.UP * 5.0
	elif not sunk:
		let_go(planar() + Vector3.UP * (5.5 if not spec.bike else 7.0), Vector3(randf_range(-2.5, 2.5), randf_range(-1, 1), randf_range(-2.5, 2.5)))


func break_lamps(p: Vector3, both: bool) -> void:
	var front := p.z < 0.0
	for list: Array in [_front_lights if front else _rear_lights]:
		for f: Array in list:
			(f[0] as MeshInstance3D).set_surface_override_material(f[1], VehicleModels.dead_lamp())
	if front:
		for k in (spec.lamps as Array).size():
			if both or signf((spec.lamps[k] as Vector3).x) == signf(p.x) or spec.bike:
				_dark_lamps[k] = true
		for k in _lamps.size():
			_lamps[k].visible = lights_on and not _dark_lamps.has(k)
	else:
		_dark_lamps["sau"] = true


func break_glass(level: int) -> void:
	for f: Array in VehicleModels.lights_of(_shell, "kinh"):
		(f[0] as MeshInstance3D).set_surface_override_material(f[1], VehicleModels.cracked(level))


## Sửa như mới (cây xăng, về lại chỗ đậu).
func repair() -> void:
	if damage:
		damage.repair()
	_dark_lamps.clear()
	_tail_level = -1
	VehicleModels.dress(_shell, paint)
	_jolt = Vector2.ZERO
	wrecked = 0.0
	if lights_on:
		lights_on = false
		set_lights(true)


func _deep(p: Vector3, water: float) -> bool:
	var g := _ray(p, 0.5, 30.0)
	return not is_finite(g) or g < water - FORD


func _drown() -> void:
	sunk = true
	_wet = 0.0
	_fall = clampf(_fall, -2.6, 0.0)
	Sounds.play("nuoc_%d" % randi_range(1, 3), "DongCo", 1.0, 0.7)
	Smash.dust(global_position + Vector3.UP * 0.8, 1.2, Color(0.9, 0.95, 1.0, 0.5))
	set_lights(false)
	if damage == null:
		_hurt_kit()
	damage.burning = false
	damage.engine = minf(damage.engine, VehicleDamage.DEAD)
	damage._puffs()
	if rider and state in [ENTERING, LEAVING, COMING]:
		release()
	elif rider and spec.bike:
		_climb_out()
	elif rider:
		say("Xe rơi xuống nước! Bấm %s để thoát ra" % Keys.text("xe"), 4.0)


## Nổi lềnh bềnh vài giây rồi chìm, đầu chúi xuống vì máy nặng.
func _sink(delta: float) -> void:
	_wet += delta
	var water := _water(global_position)
	var v := planar() * exp(-delta * 1.4)
	_put(v)
	twist *= exp(-delta * 1.0)
	var float_y := water - (0.55 if not spec.bike else 1.2)
	if _wet > 3.5:
		float_y -= (_wet - 3.5) * 0.7
	_fall = lerpf(_fall, (float_y - global_position.y) * 1.8, 1.0 - exp(-delta * 2.0))
	move_and_collide(Vector3(v.x, _fall, v.z) * delta)
	_pitch = lerpf(_pitch, -0.22 if not spec.bike else -0.1, 1.0 - exp(-delta * 0.5))
	_roll = lerpf(_roll, sin(_wet * 0.9) * 0.05, 1.0 - exp(-delta))
	global_basis = Basis(Vector3.UP, _yaw() + twist * delta) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll)
	_now = global_transform
	if rider and state == DRIVING and _wet > 2.5 and global_position.y + float(spec.half.y) < water + 0.15:
		_climb_out()
	if _wet > 14.0 or (_wet > 5.0 and is_finite(_ray(global_position, 0.3, 0.15))):
		speed = 0.0
		slip = 0.0
		if rider == null:
			_was = _now
			_draw(1.0)
			_asleep(true)


# ---------- lái ----------

func _physics_process(delta: float) -> void:
	_clock += delta
	_was = _now
	match state:
		COMING:
			_come(delta)
		ENTERING:
			_u += delta / _enter_time()
			_cues(true)
			if _u >= 1.0:
				_u = 1.0
				state = DRIVING
				rider.cam_distance = spec.cam
				say("%s: đạp   %s: phanh, lùi   %s: đạp nước rút   %s/%s: lái   %s: phanh gấp   %s: chuông   %s: đèn   %s: xuống xe" % ([Keys.text("move_forward"), Keys.text("move_back"), Keys.text("chay_nhanh"), Keys.text("move_left"), Keys.text("move_right"), Keys.text("nhay"), Keys.text("coi"), Keys.text("den_xe"), Keys.text("xe")]) if pedalled() else ("%s + %s: bốc đầu   " % [Keys.text("boc_dau"), Keys.text("move_forward")] if can_lift() else "") + "%s/%s: ga, lùi   %s: tăng tốc mạnh   %s/%s: lái   %s: phanh   %s: còi   %s: đèn   %s: xuống xe" % [Keys.text("move_forward"), Keys.text("move_back"), Keys.text("chay_nhanh"), Keys.text("move_left"), Keys.text("move_right"), Keys.text("nhay"), Keys.text("coi"), Keys.text("den_xe"), Keys.text("xe")], 7.0)
		LEAVING:
			_u += delta / _enter_time()
			_cues(false)
			if _u >= 1.0:
				var p := rider
				var spot := _exit
				release()
				p.global_position = spot
				p.yaw = p._smooth_yaw
	var gas := 0.0
	var helm := 0.0
	var hold := state != DRIVING
	hand = false
	var rush := false
	pull_up = false
	if state == DRIVING and not rider.busy:
		if _wants_out and not loose and not sunk:
			hold = true
			if absf(speed) < 0.4:
				_step_out()
		else:
			gas = Input.get_axis("move_back", "move_forward")
			hold = Input.is_action_pressed("nhay")
			hand = hold
			rush = Input.is_action_pressed("chay_nhanh")
			pull_up = can_lift() and Input.is_action_pressed("boc_dau")
		helm = Input.get_axis("move_left", "move_right")
	if state == DRIVING:
		rider.gear.tick(delta)
		if not rider.gear.ready_to_go() and not loose and not sunk: # chưa đội mũ, chưa thắt dây: máy chưa nổ
			if absf(gas) > 0.1:
				rider.gear.nag()
			gas = 0.0
			hold = true
			hand = false
		if guests.any(func(g: BackSeat) -> bool: return g.moving()): # khách đang lên, xuống
			gas = 0.0
			hold = true
			hand = false
		if pedalled():
			rush = _tire(rush and gas > 0.0 and not hold)
	drive(delta, gas, helm, rush, hold)
	if rider:
		rider.velocity = planar() if state == DRIVING else Vector3.ZERO
	elif loose or sunk:
		pass
	elif fallen or absf(speed) < 0.01 and absf(slip) < 0.01 and absf(twist) < 0.01 and _jolt.length() < 0.002 and grounded and _door < 0.01 and _prop > 0.99 and absf(_hop) < 0.002 and absf(_bank) < 0.002 and lift == 0.0:
		speed = 0.0
		_was = _now
		_draw(1.0)
		_asleep(true)


func _enter_time() -> float:
	return 1.75 if spec.door else (1.45 if spec.bike else 1.35)


func _come(delta: float) -> void:
	var p := rider
	var to: Vector3 = _path[0]
	var way := to - p.global_position
	var flat := Vector2(way.x, way.z)
	var pace := 3.4
	if flat.length() < pace * delta + 0.02:
		p.global_position = to
		_path.pop_front()
		if _path.is_empty():
			_stand = Transform3D(Basis(Vector3.UP, p._body.global_rotation.y), p.global_position)
			_u = 0.0
			state = ENTERING
			p._play("dung", 0.2)
		return
	p.global_position += way * minf(pace * delta / flat.length(), 1.0)
	p._body.global_rotation = Vector3(0, lerp_angle(p._body.global_rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 12.0)), 0)
	p._play("chay_cham", 0.15, pace / float(Player.STRIDE["chay_cham"]))


## Tiếng cửa đúng lúc trong động tác. Tiếng nổ máy: SafetyGear.tick, sau khi đội mũ, thắt dây xong.
func _cues(entering: bool) -> void:
	var list := []
	if spec.door:
		list = [["cua_xe_mo", 0.06], ["cua_xe_dong", 0.80]] if entering else [["cua_xe_mo", 0.05], ["cua_xe_dong", 0.84]]
	for c: Array in list:
		if _u >= float(c[1]) and not _played.has(c[0]):
			_played[c[0]] = true
			Sounds.play(c[0], "DongCo", 0.8)


## Đạp nước rút tốn thể lực như chạy nhanh (player.gd trừ theo `straining`); kiệt sức thì chỉ còn đạp thường. Trả về: còn rút được không.
func _tire(rush: bool) -> bool:
	straining = rush and (rider.vitals == null or rider.vitals.can_sprint())
	return straining


## Máy còn nổ được: chưa chìm, còn xăng, chưa hỏng hẳn.
func can_run() -> bool:
	return not sunk and fuel > 0.0 and (damage == null or damage.power() > 0.0)


func electric() -> bool:
	return not pedalled() and Refuel.CAPS[kind].fuel == "dien"


func _burn(delta: float, rush: bool) -> void:
	var had := fuel
	fuel = maxf(fuel - absf(speed) * delta / 1000.0 * FUEL_KM * (FUEL_RUSH if rush else 1.0) - FUEL_IDLE / 60.0 * delta, 0.0)
	if had > FUEL_LOW and fuel <= FUEL_LOW:
		say("Sắp hết pin, ghé trạm sạc ở cây xăng Hùng Sơn nhé" if electric() else "Sắp hết xăng, ghé cây xăng nhé", 5.0)


## Một bước lái. `gas`, `helm` từ -1 tới 1 (helm dương: rẽ phải); `hold`: phanh.
func drive(delta: float, gas: float, helm: float, rush := false, hold := false) -> void:
	if loose:
		_loose_step(delta, gas, helm)
		_now = global_transform
		return
	if sunk:
		_sink(delta)
		return
	if fallen:
		return
	var before := speed
	braking = false
	var able := damage.power() if damage else 1.0
	if state == DRIVING and not pedalled():
		if rider == null or rider.gear == null or rider.gear.ready_to_go():
			_burn(delta, rush and gas > 0.0)
		if fuel <= 0.0:
			able = 0.0
	var top := float(spec.top) / 3.6 * lerpf(0.35, 1.0, able)
	if pedalled() and not rush:
		top = float(spec.cruise) / 3.6
	var push := float(spec.push) * (BOOST if rush else 1.0) * able
	if damage:
		helm = clampf(helm + damage.pull * clampf(absf(speed) / 12.0, 0.0, 1.0), -1.0, 1.0)
	helm *= 1.0 - 0.55 * clampf(lift / LIFT, 0.0, 1.0) # chỉ còn bánh sau chạm đường: lái bằng cách nghiêng người, chậm hơn
	if able <= 0.0 and absf(gas) > 0.0 and (gas > 0.0) == (speed > -0.2): # máy tắt: thả trôi
		gas = 0.0
	if _pedal * gas < 0.0: # đổi từ ga sang phanh: nhả hẳn rồi mới đạp
		_pedal = 0.0
	var coast := (0.9 + absf(speed) * 0.06) * (1.0 if not pedalled() else 0.45)
	var want := 1.0 if hold else (absf(gas) if gas * speed < 0.0 and absf(speed) >= 0.2 else 0.0)
	var hard := hold and hand
	if want > _press:
		_press = move_toward(_press, want, delta * (BRAKE_IN_HARD if hard else BRAKE_IN))
	else: # vào ga lại thì nhả hẳn phanh cho xe bốc ngay
		_press = move_toward(_press, want, delta * (BRAKE_OUT if gas * speed <= 0.0 else 12.0))
	_bite = lerpf(_bite, _press, 1.0 - exp(-delta * BRAKE_SOFT))
	if want == 0.0 and _bite < 0.005:
		_bite = 0.0
	_hard_foot = move_toward(_hard_foot, 1.0 if hard else 0.0, delta * 4.0)
	_pedal = move_toward(_pedal, gas, delta * (PEDAL if absf(gas) > absf(_pedal) and gas * speed >= 0.0 else (1.5 if gas * speed < 0.0 and absf(speed) < 0.2 else 6.0)))
	if want > 0.0 and not hold: # còn đang phanh chân: giữ sẵn chút ga, dừng xong mới lùi (hay tiến) từ từ
		_pedal = clampf(_pedal, -0.3, 0.3)
	gas = _pedal
	_rear = move_toward(_rear, 1.0 if hand and absf(speed) > 5.0 and absf(helm) > 0.15 else (0.55 if absf(slip) > 3.5 else 0.0), delta * (5.0 if hand else 1.8))
	# Sắp dừng hẳn thì nhẹ phanh dần, xe đứng lại êm chứ không khựng.
	var force := float(spec.brake) * (1.0 if pedalled() else lerpf(BRAKE_FOOT, BRAKE_HARD, _hard_foot)) * lerpf(1.0, 0.42, _rear if hand else 0.0)
	force = minf(force * _bite, BRAKE_END.x + BRAKE_END.y * absf(speed))
	if hold and state == PARKED:
		speed = move_toward(speed, 0.0, float(spec.brake) * 0.35 * lerpf(0.4, 1.0, clampf(absf(speed) / 2.5, 0.0, 1.0)) * delta)
		braking = true
	elif hold:
		speed = move_toward(speed, 0.0, maxf(force, coast) * delta)
		braking = true
	elif gas > 0.0 and speed > -0.2:
		if speed < top:
			speed = minf(speed + gas * push * (1.0 - pow(maxf(speed, 0.0) / top, 1.4) * 0.92) * delta, top)
		else:
			speed = move_toward(speed, top, (2.2 if not pedalled() else 0.7) * delta)
	elif gas < 0.0 and speed < 0.2:
		speed = move_toward(speed, signf(gas) * float(spec.back), maxf(float(spec.push) * 0.7 * absf(gas), force if speed > 0.0 else 0.0) * delta)
	elif gas != 0.0: # bấm ngược chiều đang chạy: phanh
		speed = move_toward(speed, 0.0, maxf(force, coast) * delta)
		braking = true
	else:
		speed = move_toward(speed, 0.0, maxf(force, coast) * delta)
	if grounded and (absf(speed) > 0.25 or gas != 0.0) and not hold:
		speed -= 9.8 * sin(_pitch) * 0.42 * delta
	if not grounded:
		speed = before
	if road_dist.is_valid():
		_rough = lerpf(_rough, 1.0 if float(road_dist.call(Vector2(global_position.x, global_position.z))) > 2.5 else 0.0, 1.0 - exp(-delta * 4.0))
	# Thân xe nhún trên giảm xóc: chúi đầu khi phanh, ngả ra sau khi tăng ga, lắc nhẹ rồi êm lại.
	_dive_v += ((clampf((speed - before) / maxf(delta, 0.001), -9.0, 6.0) * (0.0065 if not spec.bike else 0.004) - _dive) * 80.0 - _dive_v * 11.0) * delta
	_dive += _dive_v * delta
	# Tay lái: càng nhanh góc lái càng nhỏ để không văng.
	var quick := lerpf(HELM_SLOW, HELM_FAST, smoothstep(3.0, 28.0, absf(speed)))
	if helm == 0.0:
		quick = maxf(quick, HELM_BACK)
	elif helm * _hands < 0.0: # đảo lái, chỉnh đuôi xe: nhanh tay hơn
		quick = maxf(quick * 1.5, HELM_BACK)
	_hands = move_toward(_hands, helm, delta * quick)
	# Lò xo tắt dần tới hạn: tay lái không đổi tốc độ đột ngột lúc bấm, lúc nhả hay lúc đảo phím.
	_helm_v += ((signf(_hands) * pow(absf(_hands), HELM_CURVE) - _helm) * HELM_SOFT * HELM_SOFT - 2.0 * HELM_SOFT * _helm_v) * delta
	_helm = clampf(_helm + _helm_v * delta, -1.0, 1.0)
	if _hands == 0.0 and absf(_helm) < 0.0005 and absf(_helm_v) < 0.005:
		_helm = 0.0
		_helm_v = 0.0
	var base: float = spec.axle[1] - spec.axle[0]
	var limit := minf(float(spec.steer), atan(float(spec.grip) * lerpf(TURN_IN, TURN_FAST, smoothstep(9.0, 29.0, absf(speed))) * (1.0 - 0.15 * _rough) * (1.0 + 1.3 * _rear) * base / maxf(speed * speed, 0.01)))
	if grounded: # thân xe có quán tính: vào cua, ra cua đều từ từ
		_spin = lerpf(_spin, -speed * tan(_helm * limit) / base, 1.0 - exp(-delta * _yaw_ease()))
		if absf(speed) < 0.05:
			_spin = 0.0
	var still := absf(speed) < 0.001 and absf(slip) < 0.001 and absf(twist) < 0.001 and grounded and settled
	if not still:
		var steps := maxi(1, ceili(absf(speed) * delta / STRIDE))
		for i in steps:
			_travel(delta / steps)
			if loose or sunk or fallen: # vừa lật, văng, rơi xuống nước giữa nhịp
				_now = global_transform
				return
	_jolt *= exp(-delta * 5.0)
	_tyres(hold)
	if grounded and spec.bike:
		_bank = lerpf(_bank, clampf(atan(speed * _spin / 9.8) * 0.9, -0.62 if not pedalled() else -0.46, 0.62 if not pedalled() else 0.46), 1.0 - exp(-delta * 7.0))
	elif grounded:
		_bank_v += ((clampf(-speed * _spin * 0.0075, -0.07, 0.07) - _bank) * 70.0 - _bank_v * 10.0) * delta
		_bank += _bank_v * delta
	_wheelie(delta, gas, rush, hold)
	_pedalling(delta, gas, rush, hold)
	_hop_v += (-_hop * 190.0 - _hop_v * 17.0) * delta
	_hop = clampf(_hop + _hop_v * delta, -0.07, 0.07)
	_turned = fposmod(_turned + speed * delta / float(spec.r), TAU * 20.0)
	var idle := state == PARKED
	_prop = move_toward(_prop, 1.0 if idle or (state == LEAVING and _u > 0.15) or state == COMING or (state == ENTERING and _u < 0.62) else 0.0, delta * 3.5)
	_foot_down = move_toward(_foot_down, 1.0 if absf(speed) < 0.9 else 0.0, delta * 4.5)
	_now = global_transform


## Bốc đầu: đầu xe quay lên quanh bánh sau. Nhả phím, nhả ga hay phanh thì hạ xuống.
func _wheelie(delta: float, gas: float, rush: bool, hold: bool) -> void:
	_lift_was = lift
	if not can_lift() or (lift == 0.0 and not pull_up):
		return
	var strong := clampf(float(spec.push) / 3.2, 0.84, 1.12)
	var going := pull_up and state == DRIVING and gas > 0.3 and not hold and speed > LIFT_FROM and can_run() and (grounded or lift > 0.0)
	if going:
		var want := LIFT * strong + 0.035 * sin(_clock * 2.3) # chao nhẹ quanh điểm thăng bằng
		var pace := clampf((want - lift) * 3.0, -0.9, 1.35 * strong)
		if rush and lift > want - 0.12: # vặn thêm ga: ngửa dần qua điểm thăng bằng
			pace = 0.24
			if lift > LIFT_WARN:
				say("Sắp lật ngửa! Nhả %s" % Keys.text("chay_nhanh"), 0.4)
		_lift_v = move_toward(_lift_v, pace, delta * 5.5)
	elif grounded:
		_lift_v -= delta * (6.5 * cos(lift) + (5.0 if braking else 0.0))
	lift += _lift_v * delta
	_lift_t += delta
	_lift_m += absf(speed) * delta
	if lift > LIFT_FLIP:
		_flip()
	elif lift <= 0.0:
		var down := -_lift_v
		lift = 0.0
		_lift_v = 0.0
		if down > 0.7: # bánh trước đập xuống đường
			_hop_v -= clampf(down * 0.35, 0.0, 1.0)
			Sounds.play("va_cham", "DongCo", clampf(down * 0.22, 0.15, 0.6), 0.85)
			if rider:
				rider.shake(clampf(down * 0.06, 0.0, 0.2))
		if _lift_t > 1.6 and rider:
			say("Bốc đầu %.1f giây, %d m" % [_lift_t, roundi(_lift_m)], 3.0)
		_lift_t = 0.0
		_lift_m = 0.0


## Ngửa quá đà: người tuột ra sau, xe lật.
func _flip() -> void:
	var v := planar()
	global_transform = global_transform * _reared(lift)
	lift = 0.0
	_lift_was = 0.0
	_lift_v = 0.0
	_lift_t = 0.0
	_lift_m = 0.0
	if rider:
		var who := rider
		throw_rider(v * 0.55 + Vector3.UP * 0.8)
		who.padded = 0.35
		if who.vitals:
			who.vitals.knock(body_blow(5.0 + v.length() * 0.35) * (SafetyGear.SPARE_HELMET if who.gear and who.gear.helmeted() else 1.0))
	let_go(v * 0.8 + Vector3.UP * 0.6, global_basis.x * 2.4)


## Đầu xe nhấc góc `a` quanh trục bánh sau (bánh tròn nên vẫn chạm đường).
func _reared(a: float) -> Transform3D:
	var hub := Vector3(0, spec.r, spec.axle[1])
	return Transform3D(Basis.IDENTITY, hub) * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hub)


## Đùi đĩa quay theo nhịp đạp; thôi đạp thì đứng yên còn bánh vẫn lăn (líp).
func _pedalling(delta: float, gas: float, rush: bool, hold: bool) -> void:
	if not pedalled():
		return
	var push := state == DRIVING and gas > 0.05 and not hold
	var want := clampf(absf(speed) / float(spec.r) / 1.9, 1.6, CADENCE * (1.22 if rush else 1.0)) if push else 0.0
	_cadence = move_toward(_cadence, want, delta * (14.0 if push else 22.0))
	_crank = wrapf(_crank + _cadence * delta, -PI, PI)
	_effort = move_toward(_effort, 1.0 if push and rush and speed > 1.5 else 0.0, delta * 2.6)


## Bàn đạp (k: 0 phải, 1 trái), hệ xe.
func _pedal_at(k: int) -> Vector3:
	var a := _crank + (0.0 if k == 0 else PI)
	return (spec.bb as Vector3) + Vector3(float(spec.pedal) * (1.0 if k == 0 else -1.0), -sin(a) * float(spec.arm), -cos(a) * float(spec.arm))


## Mũi chân chúc xuống bao nhiêu ở chỗ này của vòng đạp: kéo chân lên thì chúc nhiều, đạp xuống thì gần bằng.
func _toe(k: int) -> float:
	return 0.20 - 0.22 * cos(_crank + (0.0 if k == 0 else PI))


func _yaw_ease() -> float:
	return YAW_BIKE if spec.bike else YAW_CAR * clampf(sqrt(1350.0 / float(MASS.get(kind, 1350.0))), 0.55, 1.1)


func _travel(delta: float) -> void:
	var from := global_transform
	var was := [_pitch, _roll, _fall, _step]
	var turn := _spin + twist
	_gave = false
	if turn != 0.0:
		var keep := planar()
		global_basis = Basis(Vector3.UP, turn * delta) * global_basis
		if test_move(global_transform, Vector3.ZERO) and not test_move(from, Vector3.ZERO):
			global_basis = from.basis
			_spin = 0.0
			twist = 0.0
		else: # đà vẫn theo hướng cũ, lốp mới là thứ kéo xe theo hướng đầu xe
			_put(keep)
	if grounded:
		var bite := float(spec.grip) * 1.35 * (1.0 - 0.15 * _rough) * (1.0 - 0.68 * _rear) * (0.7 if state == PARKED else 1.0)
		var was_slip := slip
		slip = move_toward(slip, 0.0, bite * delta)
		if _rear < 0.05 and absf(was_slip) < 2.5: # rẽ bình thường: lốp bám, không mất đà
			speed = signf(speed) * sqrt(speed * speed + maxf(was_slip * was_slip - slip * slip, 0.0))
		twist = move_toward(twist * exp(-delta * 2.2), 0.0, 0.7 * delta)
	var side := forward().cross(Vector3.UP).normalized()
	var motion := (forward() * speed + side * slip) * delta if grounded else planar() * delta
	for i in 4:
		var hit := move_and_collide(motion, false, 0.02, false, 4)
		if hit == null:
			break
		var n := hit.get_normal()
		if n.y > 0.72: # bụng xe chạm dốc: trượt theo mặt dốc
			motion = hit.get_remainder().slide(n)
			continue
		n = Vector3(n.x, 0, n.z)
		if n.length() < 0.05:
			motion = hit.get_remainder().slide(hit.get_normal())
			continue
		n = n.normalized()
		var dir := Vector3(motion.x, 0, motion.z).normalized()
		var head_on := clampf(-dir.dot(n), 0.0, 1.0)
		var at := Vector3.ZERO # chỗ chạm trung bình
		for c in hit.get_collision_count():
			at += hit.get_position(c)
		at /= maxi(hit.get_collision_count(), 1)
		_strike(at, n, hit.get_collider(), hit)
		if loose or fallen or sunk:
			return
		motion = hit.get_remainder().slide(n) if head_on < 0.85 else Vector3.ZERO
		motion.y = 0.0
	if not _follow_ground(delta):
		if loose or sunk:
			return
		global_transform = from
		_pitch = was[0]
		_roll = was[1]
		_fall = was[2]
		_step = was[3]
		var v := planar()
		var fast := v.length()
		if fast > 1.8: # húc vào bờ đất, bậc cao, vách núi
			var dir := v.normalized()
			var wall := clampf(remap(_step_hit, 0.3, 0.8, 0.45, 1.0), 0.45, 1.0)
			var n := -dir
			if _step_side != 0.0 and not spec.bike: # chỉ một bên bánh vướng: quệt rồi bật chéo ra, không đứng khựng
				n = (-dir * 0.62 - side * _step_side * 0.78).normalized()
			var into := maxf(-v.dot(n), 0.0)
			_put((v + n * into * 1.12) * (0.92 if _step_side != 0.0 else 1.0))
			twist = clampf(twist + _step_side * into * 0.07, -4.5, 4.5)
			var h: Vector3 = spec.half
			var at := global_position + Vector3.UP * 0.45 + dir * lerpf(h.x, h.z, absf(dir.dot(forward()))) + side * h.x * (_step_side * 0.8 + randf_range(-0.25, 0.25))
			crash(into * wall, at, n)
		else:
			_put(-v * 0.15)
		return
	if not grounded or _gave:
		return
	var moved := (global_position - from.origin).dot(forward()) / maxf(delta, 0.0001)
	if absf(speed) - absf(moved) > 0.6 + absf(speed) * 0.2: # đang tì vào vật cản: kim tốc độ theo quãng đường thật
		speed = clampf(moved, minf(speed, 0.0), maxf(speed, 0.0))


func _bump(force: float) -> void:
	if _played.get("bump", -9.0) < _clock - 0.35:
		_played["bump"] = _clock
		bumps += 1
		if force < 2.5:
			Sounds.play("va_cham", "DongCo", clampf(force / 4.0, 0.15, 0.7), randf_range(0.9, 1.1))
		elif spec.bike or force < 6.0:
			Sounds.play("dam_nhe", "DongCo", clampf(force / 9.0, 0.3, 1.0), randf_range(0.85, 1.12))
		else:
			Sounds.play("dam_xe_%d" % randi_range(1, 2), "DongCo", clampf(force / 16.0, 0.35, 1.0), randf_range(0.88, 1.08))
		_hop_v += clampf(force * 0.05, 0.0, 0.6)


## Vệt lốp, tiếng rít, khói lốp khi trượt.
func _tyres(hold: bool) -> void:
	var fast := planar().length()
	var skid := 0.0
	if grounded and state != COMING:
		skid = clampf((absf(slip) - 1.6) / 5.0, 0.0, 1.0)
		if hold and fast > 6.0 and state == DRIVING:
			skid = maxf(skid, (0.35 if not hand else 0.7) * smoothstep(0.55, 0.95, _bite) * smoothstep(6.0, 10.0, fast)) # phanh tới hết lực lốp mới rít
	squeal = skid * (1.0 - 0.7 * _rough)
	var i := 0
	for x: float in ([-1.0, 1.0] if not spec.bike else [0.0]): # vệt của hai bánh sau
		var key := "%d_%d" % [get_instance_id(), i]
		i += 1
		if squeal > 0.12:
			Smash.skid(key, global_transform * Vector3(x * float(spec.track), 0, spec.axle[1]), global_basis.y, 0.2 if not spec.bike else 0.09, squeal)
		else:
			Smash.lift(key)
	if squeal > 0.5 and _clock - float(_played.get("puff", -9.0)) > 0.16:
		_played["puff"] = _clock
		Smash.dust(global_transform * Vector3(0, 0.15, spec.axle[1]), 0.35, Color(0.85, 0.85, 0.87, 0.22))


## Đặt bánh lên mặt đất; trả về false nếu phía trước là bậc quá cao, dốc quá đứng hoặc nước sâu.
func _follow_ground(delta: float) -> bool:
	var yaw := _yaw()
	var flat := Basis(Vector3.UP, yaw)
	var o := global_position
	var base: float = spec.axle[1] - spec.axle[0]
	var w := [] # cao độ mặt đất dưới từng bánh: trước trái, trước phải, sau trái, sau phải
	var sides := [-float(spec.track), float(spec.track)] if not spec.bike else [0.0]
	var worst := 0.0
	var misses := 0
	_step_hit = 0.9
	_step_side = 0.0
	for k in 2:
		for x: float in sides:
			var level := -sin(_pitch) * float(spec.axle[k]) + sin(_roll) * x
			var at := o + flat * Vector3(x, 0, spec.axle[k])
			at.y = o.y + level
			var g := _ray(at, 0.85, 1.2)
			if not is_finite(g):
				misses += 1
				g = -INF
			else:
				worst = maxf(worst, g - at.y)
			w.append(g)
	if w.size() == 4 and settled and planar().length() > 9.0 and misses == 0:
		var bank := atan2((w[1] + w[3] - w[0] - w[2]) * 0.5, float(spec.track) * 2.0)
		if absf(bank) > 0.48 and absf(w[1] - w[3]) < 0.5 and absf(w[0] - w[2]) < 0.5: # một bên bánh trèo lên bờ dốc: lật
			let_go(planar() * 0.92 + Vector3.UP * 3.0, global_basis.z * signf(bank) * 6.0)
			return false
	if grounded and settled and worst > (0.34 if not spec.bike else 0.28) and worst > _step + 0.004: # đang tì vào bậc thì vẫn lùi ra được
		_step_hit = worst
		if w.size() == 4:
			var high := maxf(w[0], w[2])
			var other := maxf(w[1], w[3])
			_step_side = (-1.0 if high > other else 1.0) if absf(high - other) > 0.22 else 0.0
		return false
	_step = worst
	if misses == w.size(): # hết đường: rơi
		if grounded and settled:
			_fall = clampf(_ride_v, 0.0, 9.0)
		grounded = false
		if _fly_off(o):
			return false
		_fall -= 9.8 * delta
		global_position.y += _fall * delta
		if terrain and global_position.y < terrain.height_at(o.x, o.z) - 6.0 and not _under_cover():
			global_position.y = terrain.surface_at(o.x, o.z) + 0.1
			_fall = 0.0
		return true
	var known: Array = w.filter(func(g: float) -> bool: return is_finite(g))
	var low: float = known.min()
	for i in w.size():
		if not is_finite(w[i]):
			w[i] = low - 0.5
	var fore: float = (w[0] + w[1]) * 0.5 if w.size() == 4 else w[0]
	var aft: float = (w[2] + w[3]) * 0.5 if w.size() == 4 else w[1]
	var pitch := atan2(fore - aft, base)
	var roll := 0.0
	if w.size() == 4:
		roll = atan2((w[1] + w[3] - w[0] - w[2]) * 0.5, float(spec.track) * 2.0)
	var y := lerpf(fore, aft, -float(spec.axle[0]) / base)
	if settled and (absf(pitch) > 0.70 and absf(pitch) > absf(_pitch) or absf(roll) > 0.62 and absf(roll) > absf(_roll)):
		return false
	if settled and o.y < _water(o) - FORD and y < _water(o) - FORD: # ngập máy
		_drown()
		return false
	var drop := o.y - y
	var falls := not grounded or drop > 0.06 + absf(speed) * delta * 0.7
	if settled and not falls: # qua đỉnh dốc nhanh quá thì bánh rời đất, xe bay theo đà
		_ride_v -= 9.8 * delta
		_ride += _ride_v * delta
		if _ride <= y:
			_ride = y
			_ride_v = speed * sin(_pitch)
		elif _ride - y > DROOP and absf(speed) > 11.0:
			falls = true
			_fall = clampf(_ride_v, -3.0, 9.0)
	if falls:
		if grounded and drop > 0.06 + absf(speed) * delta * 0.7:
			_fall = minf(_fall, 0.0)
		_fall -= 9.8 * delta
		o.y = maxf(o.y + _fall * delta, y)
		grounded = o.y <= y + 0.001
		if not grounded and _fly_off(o):
			return false
		if not grounded:
			global_transform = Transform3D(flat * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll), o)
			_pitch = move_toward(_pitch, minf(_pitch, -0.05), delta * 0.12) # đầu xe nặng, chúi dần
			return true
		var down := maxf(speed * sin(pitch) - _fall, 0.0) # độ mạnh lúc đáp, theo hướng dốc
		_fall = 0.0
		_ride = y
		_ride_v = speed * sin(pitch)
		if down > 1.5:
			_hop_v -= clampf(down * 0.14, 0.0, 1.1)
		if down > 4.0:
			_bump(down)
			_land(down)
			if loose:
				return false
	else:
		_fall = 0.0
		grounded = true
		_hop_v -= clampf((y - o.y) / maxf(delta, 0.001) * 0.02, -0.12, 0.12)
		o.y = lerpf(o.y, y, 1.0 - exp(-delta * 26.0))
	var k := 1.0 - exp(-delta * 13.0)
	_pitch = lerpf(_pitch, pitch, k)
	_roll = lerpf(_roll, roll, k)
	global_transform = Transform3D(flat * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll), o)
	return true


var _gave := false # vừa húc vào vật nhường đường được (xe khác, cột gãy)
var _step_side := 0.0 # vướng bên trái -1, bên phải 1, cả hai bên 0
var _step_hit := 0.9 # m: độ cao vật cản vừa làm _follow_ground từ chối


## Rơi cao: giao cho vật lý tự do để xe lộn đúng theo đà.
func _fly_off(o: Vector3) -> bool:
	if _fall > (-14.0 if spec.bike and state == DRIVING else -11.0) or not settled or state in [COMING, ENTERING, LEAVING] or is_finite(_ray(o, 0.5, 3.2)):
		return false
	global_position = o
	let_go(planar() + Vector3.UP * _fall, global_basis.x * (-0.35 if not spec.bike else -0.7) + Vector3.UP * (_spin + twist))
	return true


func _land(down: float) -> void:
	if spec.bike and down > 8.5 and rider and state == DRIVING:
		crash(down * 0.8, global_position, Vector3.UP)
	elif down > 6.5:
		var under := global_transform * Vector3(0, 0.3, -float(spec.half.z) * 0.5)
		if damage == null:
			_hurt_kit()
		damage.hit((down - 3.0) * 0.7, under, Vector3.UP)
		if rider:
			rider.shake(clampf(down * 0.05, 0.1, 0.8))
			if rider.vitals and down > 12.0:
				rider.vitals.knock((down - 12.0) * 4.0)


## Trong hang, dưới cầu: mặt đất thật nằm dưới địa hình là bình thường.
func _under_cover() -> bool:
	return global_position.y > -30.0 and is_finite(_ray(global_position, 0.5, 40.0))


func _ray(at: Vector3, up: float, down: float) -> float:
	var skip: Array[RID] = [get_rid()]
	if rider:
		skip.append(rider.get_rid())
	if loose:
		skip.append(loose.get_rid())
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * up, at - Vector3.UP * down, 1, skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return -INF if hit.is_empty() or (hit.normal as Vector3).y < 0.35 else (hit.position as Vector3).y


func _water(p: Vector3) -> float:
	return maxf(sea_level, terrain.lake_level_at(p.x, p.z)) if terrain else sea_level


## Đặt xe đang đậu xuống đúng mặt đất (đất ở xa chỉ có khi người chơi tới gần). Trả về false nếu chưa có mặt đất.
func settle() -> bool:
	if settled:
		return true
	var g := _ray(global_position, 2.5, 6.0)
	if not is_finite(g):
		return false
	global_position.y = g
	for i in 40:
		_follow_ground(0.05)
	settled = true
	_fall = 0.0
	grounded = true
	_hop = 0.0
	_hop_v = 0.0
	_now = global_transform
	_was = _now
	_draw(1.0)
	return true


## Trả xe về chỗ đậu ban đầu.
func go_home() -> void:
	drop_guests()
	if loose:
		_drop_loose()
	global_transform = home
	fuel = maxf(fuel, 80.0)
	speed = 0.0
	slip = 0.0
	twist = 0.0
	fallen = false
	sunk = false
	if damage:
		repair()
	show_hat(true)
	_pitch = 0.0
	_roll = 0.0
	_bank = 0.0
	lift = 0.0
	_lift_v = 0.0
	_lift_was = 0.0
	settled = false
	away = 0.0
	_now = home
	_was = home
	_draw(1.0)


# ---------- hình ảnh: thân, bánh, cửa, người ----------

func _process(delta: float) -> void:
	_draw(Engine.get_physics_interpolation_fraction())
	if rider:
		_figure(delta)
		_follow_camera(delta)


func _draw(t: float) -> void:
	var at := _was.interpolate_with(_now, t)
	var free := loose != null or fallen or sunk
	var tilt := 0.0 if free else _bank + (PARK_LEAN * _prop if spec.bike else 0.0) + _jolt.y
	if pedalled() and not free: # dừng thì nghiêng về chân chống; nhổm người đạp thì xe lắc qua lại
		tilt += (0.10 * _foot_down if state == DRIVING else 0.0) + 0.085 * _effort * cos(_crank)
	var nose := 0.0 if spec.bike or free else _dive + _jolt.x
	if damage and not free:
		tilt += damage.sag.y
		nose += damage.sag.x
	at = at * Transform3D(Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, nose), Vector3(0, 0.0 if spec.bike else _hop, 0))
	if lift > 0.0 and not free:
		at = at * _reared(lerpf(_lift_was, lift, t))
	_shell.global_transform = at
	var steer := _steer_angle()
	for n: String in ["banh_truoc_t", "banh_truoc_p", "banh_sau_t", "banh_sau_p", "banh_truoc_g", "banh_sau_g"]:
		if _parts.has(n):
			var turn := Basis(Vector3.UP, -steer if n in ["banh_truoc_t", "banh_truoc_p"] else 0.0) * Basis(Vector3.RIGHT, -_turned)
			var o: Vector3 = (_rest[n] as Transform3D).origin
			if not spec.bike: # thân nhún, bánh vẫn dính đường
				o.y -= _hop
			(_parts[n] as Node3D).transform = Transform3D(turn, o)
	if _parts.has("co_lai"):
		var rake: float = spec.get("rake", RAKE)
		var axis := Vector3(0, cos(rake), sin(rake))
		var a := -steer * 0.8 + 0.42 * _prop
		(_parts.co_lai as Node3D).transform = Transform3D(Basis(axis, a), (_rest.co_lai as Transform3D).origin)
	if _parts.has("dui_dia"):
		(_parts.dui_dia as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, -_crank), spec.bb)
		for k in 2:
			(_parts[["ban_dap_p", "ban_dap_t"][k]] as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, -_toe(k)), _pedal_at(k))
	if _parts.has("volang"):
		(_parts.volang as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, spec.get("tilt", -0.40)) * Basis(Vector3.BACK, -_helm * 1.5), (_rest.volang as Transform3D).origin)
	if _parts.has("chan_chong"):
		(_parts.chan_chong as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, FOLD * (1.0 - _prop)), (_rest.chan_chong as Transform3D).origin)
	if _parts.has("cua"):
		(_parts.cua as Node3D).transform = Transform3D(Basis(Vector3.UP, -1.12 * _door), (_rest.cua as Transform3D).origin)
	_tail(2 if braking and state == DRIVING else (1 if lights_on else 0))
	if _spare and _spare.visible:
		_spare.global_transform = at * hat_rest()


## Để một chiếc mũ bảo hiểm trên xe máy đang đậu.
func keep_hat(colour: Color) -> void:
	hat_colour = colour
	_spare = MeshInstance3D.new()
	_spare.mesh = SafetyGear.hat(colour)
	_spare.top_level = true
	_spare.visibility_range_end = 45.0
	_spare.visibility_range_end_margin = 4.0
	add_child(_spare)
	_draw(1.0)


func show_hat(on: bool) -> void:
	if _spare and _spare.visible != on:
		_spare.visible = on and not ruined()
		if _spare.visible:
			_spare.global_transform = _shell.global_transform * hat_rest()


## Mũ úp trên gương phải, hệ xe; quay theo tay lái.
func hat_rest() -> Transform3D:
	var bar: Transform3D = (_parts.co_lai as Node3D).transform
	return bar * Transform3D(Basis.from_euler(Vector3(0.10, PI + 0.25, -0.16)), SafetyGear.MIRROR)


func _steer_angle() -> float:
	var base: float = spec.axle[1] - spec.axle[0]
	return _helm * minf(float(spec.steer), atan(float(spec.grip) * base / maxf(speed * speed, 0.01)) * 1.5)


static func _ease(u: float, a: float, b: float) -> float:
	return smoothstep(a, b, u)


## Người lái: chỗ đứng <-> chỗ ngồi, tay chân đặt đúng chỗ.
func _figure(_delta: float) -> void:
	var p := rider
	if state == COMING:
		_door = 0.0
		return
	var u := 1.0
	if state == ENTERING:
		u = _u
	elif state == LEAVING:
		u = 1.0 - _u
	var going := _ease(u, 0.22, 0.66) if spec.door else (_ease(u, 0.12, 0.72))
	var sit := _ease(u, 0.24, 0.60) if spec.door else _ease(u, 0.22 if spec.bike else 0.30, 0.74)
	var hands := _ease(u, 0.70, 0.92) if not spec.bike else _ease(u, 0.05, 0.35)
	if spec.door:
		_door = _ease(u, 0.02, 0.22) * (1.0 - _ease(u, 0.66, 0.84))
	var hips: Vector3 = spec.hips
	if pedalled() and state == DRIVING: # nhổm khỏi yên khi đạp nước rút, dừng thì trườn tới trước yên cho chân chạm đất
		hips += Vector3(0.022 * cos(_crank) * (0.4 + _effort), 0.085, -0.17) * Vector3(1, _effort, _effort) + Vector3(-0.02, -0.075, -0.12) * _foot_down
	var seat := _shell.global_transform * Transform3D(Basis.IDENTITY, Vector3(hips.x, 0, hips.z))
	# Quay mặt vào xe rồi mới xoay về phía trước.
	var face := _yaw() + (0.0 if spec.bike else -PI * 0.5) * (1.0 if u < 1.0 else 0.0)
	var yaw := lerp_angle(_stand.basis.get_euler().y, face, _ease(u, 0.0, 0.20))
	var from := Transform3D(Basis(Vector3.UP, yaw), _stand.origin)
	var body := from.interpolate_with(seat, going)
	if spec.has("climb"): # bước lên sàn cao
		body.origin.y += sin(going * PI) * float(spec.climb)
	p._body.global_transform = body
	p._body.visible = p._dist > 0.85
	if state == DRIVING or p._anim.current_animation != "dung":
		p._play("dung", 0.2)
	var anchor := _shell.global_transform * Vector3(hips.x * 0.4, 0, 0)
	p.global_position = _stand.origin.lerp(anchor, going) if u < 1.0 else anchor
	p._body.global_transform = body
	# Tư thế, tính theo hệ xe.
	var sk := _pose.get_skeleton()
	_pose.frame = sk.global_transform.affine_inverse() * _shell.global_transform
	_pose.hips = hips
	_pose.lean = float(spec.lean) + (0.10 * clampf(speed * 3.6 / float(spec.top), 0.0, 1.0) if spec.bike else 0.0) + (sin(sit * PI) * 0.75 if spec.door else 0.0) + 0.16 * _effort + 0.30 * lift
	_pose.nod = lift * 0.75 # bốc đầu: người ngả theo xe, mắt vẫn nhìn đường
	_pose.turn = -_helm * (0.10 if spec.bike else 0.04)
	_pose.spread = (0.30 if not pedalled() else 0.10) if spec.bike else 0.14
	_pose.w_hips = sit
	_pose.w_hands = [hands, hands]
	var foot_r: Vector3 = spec.feet[0]
	var foot_l: Vector3 = spec.feet[1]
	_pose.toes = [0.0, 0.0]
	if pedalled(): # cổ chân ở sau và trên trục bàn đạp, nửa trước bàn chân đè lên bàn đạp
		var ankle := Vector3(0, 0.092, 0.115)
		foot_r = _pedal_at(0) + Basis(Vector3.RIGHT, -_toe(0)) * ankle
		foot_l = _pedal_at(1) + Basis(Vector3.RIGHT, -_toe(1)) * ankle
		_pose.toes = [_toe(0) * _ease(u, 0.5, 0.9), _toe(1) * _ease(u, 0.8, 1.0) * (1.0 - _foot_down)]
	var step_r := _ease(u, 0.30, 0.62)
	var step_l := _ease(u, 0.44, 0.76)
	if spec.bike:
		step_r = _ease(u, 0.14, 0.66)
		step_l = _ease(u, 0.70, 0.95)
		# Dừng xe thì chống chân trái, hai chân nếu dừng hẳn lâu.
		var down := _foot_down if state == DRIVING else 1.0
		var floor_l := _shell.to_local(Vector3(_shell.global_position.x, _now.origin.y, _shell.global_position.z)).y + 0.075
		foot_l = foot_l.lerp(Vector3(-0.30, floor_l, 0.02), down)
		if u < 1.0 and step_r < 1.0: # chân phải vắt qua yên
			var stand_r := _shell.to_local(_stand * Vector3(0.10, 0.07, 0.0))
			foot_r = stand_r.lerp(foot_r if pedalled() else spec.feet[0], step_r) + Vector3(0, 0.80, 0.62) * sin(step_r * PI)
			step_r = 1.0 if u > 0.14 else 0.0
	elif step_r < 1.0:
		foot_r.y += sin(step_r * PI) * 0.22
	_pose.feet = [foot_r, foot_l]
	_pose.w_feet = [step_r, step_l]
	if spec.bike:
		var bar: Transform3D = (_parts.co_lai as Node3D).transform
		var g: Vector3 = spec.grips
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			_pose.hands[k] = bar * Vector3(s * g.x, g.y, g.z)
			_pose.reach[k] = bar.basis * Vector3(-s * 0.25, -0.12, -1.0)
			_pose.press[k] = bar.basis * Vector3(0, -1.0, 0.15)
	else:
		var wheel: Transform3D = (_parts.volang as Node3D).transform
		var tilt := Basis(Vector3.RIGHT, wheel.basis.get_euler().x)
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			var a := -_helm * 0.75 + (0.35 if k == 0 else PI - 0.35)
			_pose.hands[k] = wheel.origin + tilt * Vector3(cos(a), sin(a), 0) * float(spec.wheel)
			_pose.reach[k] = tilt * Vector3(-s * 0.35, 0.55, -0.75)
			_pose.press[k] = tilt * Vector3(-s * 1.0, 0.0, -0.45)
	if state == DRIVING:
		p.gear.hands(_pose)


## Camera tự về sau lưng xe khi người chơi thôi xoay chuột; chạy nhanh thì góc nhìn rộng ra.
func _follow_camera(delta: float) -> void:
	var p := rider
	if state != DRIVING:
		return
	# Camera theo hướng xe trễ một nhịp, vào cua thì thấy hông xe, ra cua thì từ từ về sau lưng.
	var nose := _yaw()
	if not is_finite(_cam_yaw):
		_cam_yaw = nose
	var turn := angle_difference(_cam_yaw, nose) * (1.0 - exp(-delta * CAM_TURN))
	_cam_yaw = wrapf(_cam_yaw + turn, -PI, PI)
	p.yaw += turn
	p._smooth_yaw += turn
	if p.look_age > 1.4 and absf(speed) > 1.5:
		var back := _cam_yaw + (PI if speed < -1.5 else 0.0)
		var k := 1.0 - exp(-delta * clampf(absf(speed) * 0.22, 0.4, 2.6))
		p.yaw = lerp_angle(p.yaw, back, k)
		p.pitch = lerpf(p.pitch, -0.20 - _pitch * -0.5, k * 0.6)
	var wide := 14.0 * smoothstep(11.0, 36.0, absf(speed))
	p.camera.fov = lerpf(p.camera.fov, Settings.number("goc_nhin") + wide, 1.0 - exp(-delta * 3.0))


# ---------- đèn, còi, dòng chữ ----------

func honk() -> void:
	if state == DRIVING and _played.get("horn", -9.0) < _clock - 0.3:
		_played["horn"] = _clock
		horns += 1
		Sounds.play(spec.horn, "DongCo", 0.9)


func set_lights(on: bool) -> void:
	if on == lights_on:
		return
	lights_on = on
	if on and _lamps.is_empty():
		for at: Vector3 in spec.lamps:
			var s := SpotLight3D.new()
			s.position = at
			s.rotation.x = -0.10
			s.spot_range = 34.0 if not spec.bike else 26.0
			s.spot_angle = 34.0
			s.spot_attenuation = 0.8
			s.light_color = Color(1.0, 0.94, 0.82)
			s.light_energy = 5.0 if not spec.bike else 6.5
			s.light_specular = 0.3
			s.shadow_enabled = false
			_shell.add_child(s)
			_lamps.append(s)
	for k in _lamps.size():
		_lamps[k].visible = on and not _dark_lamps.has(k)
	for f: Array in _front_lights:
		if not _dark_lamps.is_empty() or ruined():
			break
		(f[0] as MeshInstance3D).set_surface_override_material(f[1], VehicleModels.lamp(on))


func _tail(level: int) -> void:
	if level == _tail_level:
		return
	_tail_level = level
	if _dark_lamps.has("sau") or ruined():
		return
	for f: Array in _rear_lights:
		(f[0] as MeshInstance3D).set_surface_override_material(f[1], VehicleModels.tail(level))


func status() -> String:
	if state == COMING or state == ENTERING:
		return "Đang lên %s" % spec.name
	if state == LEAVING:
		return "Đang xuống xe"
	if rider and rider.gear and not rider.gear.ready_to_go() and not loose and not sunk:
		return "%s   %s: xuống xe\n%s" % [str(spec.name).to_upper(), Keys.text("xe"), rider.gear.words()]
	var text := "%s   %s: xuống xe" % [str(spec.name).to_upper(), Keys.text("xe")] # tốc độ nằm ở đồng hồ góc phải dưới (hud_speed.gd)
	var worry := damage.words() if damage else ""
	if fuel <= 0.0:
		worry = "Hết %s: gọi thợ sửa xe bằng điện thoại hoặc lấy xe khác" % ("pin" if electric() else "xăng")
	if worry != "":
		text += "\n" + worry
	return text + ("\n" + said if _clock < _said_until else "")
