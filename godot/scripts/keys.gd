class_name Keys
## Bảng phím của cả game: mỗi hành động một dòng, người chơi đổi được trong Cài đặt (Esc), lưu ở user://settings.cfg mục [keys].
##
## Thêm phím mới: thêm một dòng vào LIST, rồi trong code dùng `event.is_action_pressed("tên")` (bấm một lần)
## hoặc `Input.is_action_pressed("tên")` (giữ). Lời nhắc trên màn hình ghi phím bằng `Keys.text("tên")`, đừng viết chết chữ cái.
## Menu Cài đặt, bảng phím F1 và việc lưu tự có, không phải sửa gì thêm.

const WALK := 1 # chỉ dùng khi đi bộ, lái thuyền
const FLY := 2 # chỉ dùng khi bay xem bản đồ
const DRIVE := 4 # chỉ dùng khi đang lái xe
const RIDE := 8 # chỉ dùng khi đang ngồi xe buýt
const ALL := 7

## [tên hành động, tên hiện cho người chơi, nhóm, phím mặc định (vị trí trên bàn phím QWERTY), dùng lúc nào]
const LIST := [
	["move_forward", "Đi tới / tăng ga", "Di chuyển", KEY_W, ALL],
	["move_back", "Đi lùi / phanh, lùi xe, lùi thuyền", "Di chuyển", KEY_S, ALL],
	["move_left", "Sang trái", "Di chuyển", KEY_A, ALL],
	["move_right", "Sang phải", "Di chuyển", KEY_D, ALL],
	["chay_nhanh", "Chạy, bơi nhanh / ga mạnh (giữ)", "Di chuyển", KEY_SHIFT, ALL],
	["di_bo", "Đi thong thả (giữ)", "Di chuyển", KEY_CTRL, WALK],
	["nhay", "Nhảy, leo / phanh xe", "Di chuyển", KEY_SPACE, WALK | DRIVE],
	["ngoi", "Ngồi xuống / đứng lên", "Di chuyển", KEY_C, WALK],
	["danh", "Đấm / đá (giữ)", "Hành động", MOUSE | MOUSE_BUTTON_LEFT, WALK],
	["do_don", "Đỡ đòn, thủ thế (giữ)", "Hành động", MOUSE | MOUSE_BUTTON_RIGHT, WALK],
	["xoay_chuot", "Hiện/ẩn con trỏ chuột", "Di chuyển", KEY_Z, ALL],
	["bay", "Đổi đi bộ / bay", "Di chuyển", KEY_F2, ALL],
	["move_up", "Bay lên", "Di chuyển", KEY_E, FLY],
	["move_down", "Bay xuống", "Di chuyển", KEY_Q, FLY],
	["xe", "Lên / xuống xe (giữ: ngồi ghế sau), đợi xe buýt", "Hành động", KEY_F, WALK | DRIVE | RIDE],
	["buyt_toi", "Xe buýt: tới luôn trạm đang chọn", "Hành động", KEY_SPACE, RIDE],
	["buyt_nhin", "Xe buýt: nhìn trong / ngoài xe", "Hành động", KEY_X, RIDE],
	["an_toan", "Đội mũ bảo hiểm / thắt dây an toàn", "Hành động", KEY_B, DRIVE],
	["boc_dau", "Bốc đầu xe máy (giữ cùng ga)", "Hành động", KEY_CTRL, DRIVE],
	["coi", "Bấm còi xe", "Hành động", KEY_G, DRIVE],
	["den_xe", "Bật / tắt đèn xe", "Hành động", KEY_X, DRIVE],
	["an", "Ăn", "Hành động", KEY_E, WALK | DRIVE | RIDE],
	["uong", "Uống nước", "Hành động", KEY_Q, WALK | DRIVE | RIDE],
	["balo", "Mở balo", "Hành động", KEY_TAB, WALK | DRIVE | RIDE],
	["dien_thoai", "Điện thoại", "Hành động", KEY_UP, WALK | DRIVE],
	["nhat_do", "Nhặt đồ, mua đồ ở quầy, cầm vòi xăng, dùng ATM, tập gym, làm việc", "Hành động", KEY_G, WALK],
	["nhan_viec", "Nhận cuốc xe, nhận đơn", "Hành động", KEY_ENTER, WALK | DRIVE],
	["thuyen", "Lên / rời thuyền", "Hành động", KEY_X, WALK],
	["chat", "Nhắn tin (chat)", "Hành động", KEY_SLASH, ALL | RIDE],
	["noi", "Bật / tắt micro để nói", "Hành động", KEY_QUOTELEFT, ALL | RIDE],
	["ban_do", "Bản đồ, chỉ đường", "Hành động", KEY_M, ALL],
	["bang_phim", "Bảng phím và thông số", "Màn hình", KEY_F1, ALL],
	["do_hoa", "Đổi mức đồ họa", "Màn hình", KEY_F3, ALL],
	["chup_anh", "Chụp ảnh", "Màn hình", KEY_F12, ALL],
	["gio_tien", "Cho giờ trôi nhanh hơn", "Màn hình", KEY_BRACKETRIGHT, ALL],
	["gio_lui", "Cho giờ trôi ngược lại", "Màn hình", KEY_BRACKETLEFT, ALL],
	["den_cho", "Chợ Cát Bà, quán, tiệm, gym, trung tâm nghề", "Đến nhanh", KEY_COMMA, ALL],
	["den_truong_th", "Trường Nguyễn Văn Trỗi, quán nước mía", "Đến nhanh", KEY_V, ALL],
	["den_truong_thcs", "Trường THCS, trà đá, Long Coffee", "Đến nhanh", KEY_B, WALK | FLY],
	["den_truong_thpt", "Trường THPT, Mixue, Kati, Ăn Vặt", "Đến nhanh", KEY_N, ALL],
	["den_san", "Sân vận động", "Đến nhanh", KEY_L, ALL],
	["den_phao_dai", "Pháo đài Thần công", "Đến nhanh", KEY_P, ALL],
	["den_tung_thu", "Bãi Tùng Thu, khu Cái Giá", "Đến nhanh", KEY_T, ALL],
	["den_ven_bien", "Đường ven biển", "Đến nhanh", KEY_K, ALL],
	["den_ben_beo", "Bến Bèo", "Đến nhanh", KEY_J, ALL],
	["den_vuon", "Vườn quốc gia, Hang Quân Y", "Đến nhanh", KEY_I, ALL],
	["den_gia_luan", "Bến phà Gia Luận", "Đến nhanh", KEY_U, ALL],
	["den_cong_an", "Công an, bệnh viện", "Đến nhanh", KEY_O, ALL],
	["den_cay_xang", "Hai cây xăng", "Đến nhanh", KEY_R, ALL],
	["den_khe_sau", "Khe Sâu, tổ dân phố 3", "Đến nhanh", KEY_Y, ALL],
	["den_lan_ha", "Vịnh Lan Hạ", "Đến nhanh", KEY_H, ALL],
	["den_1", "Địa danh số 1", "Đến nhanh", KEY_1, ALL],
	["den_2", "Địa danh số 2", "Đến nhanh", KEY_2, ALL],
	["den_3", "Địa danh số 3", "Đến nhanh", KEY_3, ALL],
	["den_4", "Địa danh số 4", "Đến nhanh", KEY_4, ALL],
	["den_5", "Địa danh số 5", "Đến nhanh", KEY_5, ALL],
	["den_6", "Địa danh số 6", "Đến nhanh", KEY_6, ALL],
	["den_7", "Địa danh số 7", "Đến nhanh", KEY_7, ALL],
	["den_8", "Địa danh số 8", "Đến nhanh", KEY_8, ALL],
	["den_9", "Địa danh số 9", "Đến nhanh", KEY_9, ALL],
	["den_10", "Địa danh số 10", "Đến nhanh", KEY_0, ALL],
]
const NAMES := {KEY_SPACE: "Space", KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_ENTER: "Enter", KEY_BACKSPACE: "Backspace",
	KEY_UP: "Mũi tên lên", KEY_DOWN: "Mũi tên xuống", KEY_LEFT: "Mũi tên trái", KEY_RIGHT: "Mũi tên phải", KEY_COMMA: "Dấu phẩy (,)", KEY_SLASH: "/", KEY_QUOTELEFT: "` (dưới phím Esc)"}
const MICE := {MOUSE_BUTTON_LEFT: "Chuột trái", MOUSE_BUTTON_RIGHT: "Chuột phải", MOUSE_BUTTON_MIDDLE: "Chuột giữa", MOUSE_BUTTON_XBUTTON1: "Chuột cạnh 1", MOUSE_BUTTON_XBUTTON2: "Chuột cạnh 2"}
const MOUSE := 1 << 40 # mã nút chuột cất chung một số nguyên với mã phím

const ADMIN := ["bay", "gio_tien", "gio_lui", "buyt_toi"] # cùng cả nhóm "Đến nhanh": chỉ tài khoản quản trị dùng được

static var _codes := {} # hành động -> mã đang dùng


## Gọi một lần lúc mở game, trước khi đọc phím. `saved`: mục [keys] trong settings.cfg.
static func setup(saved: Dictionary) -> void:
	for r: Array in LIST:
		if not InputMap.has_action(r[0]):
			InputMap.add_action(r[0], 0.2)
		_put(r[0], int(saved.get(r[0], r[3])))
	# Phím mới thêm ở bản sau mà trùng phím người chơi đã tự đặt: phím tự đặt được giữ, việc mới để trống chờ gán trong Cài đặt.
	for r: Array in LIST:
		if not saved.has(r[0]) and saved.has(clash(r[0], code(r[0]))):
			_put(r[0], 0)


static func _put(action: String, code: int) -> void:
	_codes[action] = code
	InputMap.action_erase_events(action)
	if code == 0 or not allowed(action):
		return
	if code & MOUSE:
		var m := InputEventMouseButton.new()
		m.button_index = (code & 0xff) as MouseButton
		InputMap.action_add_event(action, m)
	else:
		var k := InputEventKey.new()
		k.physical_keycode = code as Key
		InputMap.action_add_event(action, k)


## Người đang chơi có được dùng hành động này không. Không được thì phím không gắn vào InputMap, không hiện trong Cài đặt và bảng phím.
static func allowed(action: String) -> bool:
	return Account.power() or not (action in ADMIN or row(action)[2] == "Đến nhanh")


static func row(action: String) -> Array:
	for r: Array in LIST:
		if r[0] == action:
			return r
	return []


static func code(action: String) -> int:
	return _codes.get(action, 0)


## Tên phím đang gán, theo đúng kiểu bàn phím của máy.
static func text(action: String) -> String:
	return code_text(code(action))


static func code_text(c: int) -> String:
	if c == 0:
		return "chưa gán"
	if c & MOUSE:
		return MICE.get(c & 0xff, "Chuột %d" % (c & 0xff))
	if NAMES.has(c):
		return NAMES[c]
	var shown := DisplayServer.keyboard_get_keycode_from_physical(c as Key) if DisplayServer.get_name() != "headless" else c
	match shown:
		KEY_BRACKETLEFT: return "["
		KEY_BRACKETRIGHT: return "]"
	return OS.get_keycode_string((shown if shown != 0 else c) as Key)


## Mã của phím hay nút chuột vừa bấm; 0 nếu không nhận làm phím tắt (Esc, chuột trái, chuột phải, lăn chuột).
static func code_of(event: InputEvent) -> int:
	if event is InputEventKey:
		var k := event as InputEventKey
		var c: int = k.physical_keycode if k.physical_keycode != 0 else k.keycode
		return 0 if c == KEY_ESCAPE else c
	if event is InputEventMouseButton and MICE.has((event as InputEventMouseButton).button_index) and (event as InputEventMouseButton).button_index > MOUSE_BUTTON_RIGHT:
		return MOUSE | (event as InputEventMouseButton).button_index
	return 0


## Hành động khác đang dùng phím này trong cùng lúc chơi (ăn và bay lên cùng phím E thì không vướng nhau).
static func clash(action: String, c: int) -> String:
	if c == 0:
		return ""
	var when: int = row(action)[4]
	for r: Array in LIST:
		if r[0] != action and code(r[0]) == c and int(r[4]) & when:
			return r[0]
	return ""


## Gán phím. Phím đang thuộc hành động khác thì hai hành động đổi phím cho nhau; trả về tên các hành động đã phải đổi theo.
static func bind(action: String, c: int) -> Array[String]:
	var old := code(action)
	var moved: Array[String] = []
	_put(action, c)
	while true:
		var other := clash(action, c)
		if other == "":
			break
		_put(other, 0) # tránh lặp vô hạn, rồi mới đưa phím cũ sang
		if clash(other, old) == "" and old != c:
			_put(other, old)
		moved.append(other)
	return moved


## Các phím khác mặc định, để lưu.
static func changes() -> Dictionary:
	var out := {}
	for r: Array in LIST:
		if code(r[0]) != int(r[3]):
			out[r[0]] = code(r[0])
	return out
