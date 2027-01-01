class_name NetProto
## Phần dùng chung của máy khách và máy chủ: phiên bản, hằng số, gói tin. Đổi cách đóng gói thì tăng VERSION.
## Gói trạng thái của một người: mode, clip, pace, flags, t (ms, 16 bit), x, z (cm), y (2 cm), yaw. Lái xe thì vị trí, hướng là của xe và thêm:
## mã xe, chúi, nghiêng, tay lái, tốc độ (0,4 m/s), đèn phanh còi, góc bốc đầu. Ngồi sau thì thêm: mã xe, số ghế.

const VERSION := 4
const TICK := 15 # lần gửi mỗi giây
const WALK := 0
const RIDE := 1 # đang lái xe; mã NONE: thuyền, xe buýt, chưa đồng bộ, máy khác chỉ thấy tên
const AWAY := 2 # đang bay xem map: không ai thấy
const SEAT := 3 # ngồi ghế sau
const EXTRA := [0, 10, 0, 3] # byte thêm theo mode
const SIZE := 18
const OWN := 1000 # mã xe riêng = OWN + slot (slot dưới 64000)
const BOAT := 50000 # mã thuyền = BOAT + thứ tự ở bến Bèo
const BOATS := 100
const NPC := 51000 # mã xe NPC, xe buýt để ngồi nhờ
const NONE := 65535

const F_LOW := 1 # ngồi
const F_SWIM := 2
const F_DOWN := 4 # ngã, văng
const F_GUARD := 8 # đang đỡ đòn
const F_DODGE := 16
const F_AGAIN := 192 # 2 bit: động tác một lần vừa đánh lại từ đầu

const CLOCK_RATE := 30.0 # giờ game nhanh gấp bấy nhiêu lần giờ thật (DayNight: 1440 / DAY_MINUTES)
const CLOCK_START := "2027-06-01T07:00:00"
const CHAT_MAX := 200
const VOICE_MAX := 1000

static var _homes: Array = []


## Chỗ đậu gốc của các xe đậu sẵn: [x, z] hệ Godot.
static func homes() -> Array:
	if _homes.is_empty():
		for e: Array in JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles.json")).vehicles:
			_homes.append(Vector2(float(e[2]), -float(e[3])))
	return _homes


static func fixed() -> int:
	return homes().size()


static func person(mode: int, clip: int, pace: float, flags: int, t: int, at: Vector3, yaw: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	b[0] = mode
	b[1] = clampi(clip, 0, 255)
	b[2] = clampi(int(pace * 50.0), 0, 255)
	b[3] = flags
	b.encode_u16(4, t & 0xffff)
	_place(b, 6, at, yaw)
	return b


static func _place(b: PackedByteArray, i: int, at: Vector3, yaw: float) -> void:
	b.encode_s32(i, roundi(at.x * 100.0))
	b.encode_s32(i + 4, roundi(at.z * 100.0))
	b.encode_s16(i + 8, clampi(roundi(at.y * 50.0), -32768, 32767))
	b.encode_u16(i + 10, roundi(fposmod(yaw, TAU) / TAU * 65535.0))


static func valid(b: PackedByteArray) -> bool:
	return b.size() >= SIZE and b[0] <= SEAT and b.size() == SIZE + EXTRA[b[0]]


static func at(b: PackedByteArray, i := 0) -> Vector3:
	return Vector3(b.decode_s32(i + 6) * 0.01, b.decode_s16(i + 14) * 0.02, b.decode_s32(i + 10) * 0.01)


## Đọc một gói ở vị trí `i` thành Dictionary cho phần hiển thị.
static func read(b: PackedByteArray, i: int) -> Dictionary:
	var m := b[i]
	var d := {"mode": m, "clip": b[i + 1], "pace": b[i + 2] / 50.0, "flags": b[i + 3], "t": b.decode_u16(i + 4), "at": at(b, i), "yaw": b.decode_u16(i + 16) / 65535.0 * TAU}
	if m == RIDE or m == SEAT:
		d.car = b.decode_u16(i + 18)
	if m == RIDE:
		d.pitch = b.decode_s16(i + 20) / 32767.0 * PI
		d.roll = b.decode_s16(i + 22) / 32767.0 * PI
		d.helm = b.decode_s8(i + 24) / 127.0
		d.speed = b.decode_s8(i + 25) * 0.4
		d.bits = b[i + 26]
		d.lift = b[i + 27] / 255.0 * PI
	elif m == SEAT:
		d.seat = b[i + 20]
	return d


## Bỏ ký tự điều khiển, gộp dấu cách, cắt ngắn.
static func tidy(text: String, most: int) -> String:
	var out := ""
	for i in mini(text.length(), most * 4):
		var c := text.unicode_at(i)
		if c >= 32 and c != 127 and not (c >= 0x200b and c <= 0x200f) and not (c >= 0x202a and c <= 0x202e) and not (c >= 0x2066 and c <= 0x2069):
			out += text[i]
	return " ".join(out.split(" ", false)).left(most)
