extends SceneTree
## Thử chat và voice chat: phím /, khung tự ẩn, lọc chữ, nén giọng, tiếng qua một "Net" giả nối hai đầu, nghe thử micro.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_chat.gd -- --no-traffic --no-bus
## Thêm --mic để thử micro thật của máy. Xem hình: --pics=thư_mục [--back=ảnh_nền.png] (chạy có màn hình). Hai việc này thì bỏ --fixed-fps.

var _main: Node
var _bad := 0
var _args := {}


class FakeNet: # đúng bề mặt của autoload Net; gửi gì thì giữ lại, tests tự phát tín hiệu như máy chủ
	extends Node
	signal chat_got(who: int, name: String, text: String)
	signal voice_got(who: int, data: PackedByteArray)
	var live := false
	var texts := []
	var packets: Array[PackedByteArray] = []
	var body: Node3D
	func send_chat(t: String) -> void: texts.append(t)
	func send_voice(d: PackedByteArray) -> void: packets.append(d)
	func person(_who: int) -> Node3D: return body
	func name_of(_who: int) -> String: return "Hải Đăng"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_run.call_deferred()


func _ok(what: String, good: bool, note := "") -> void:
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])
	_bad += 0 if good else 1


func _wait(s: float) -> void:
	while s > 0.0: # theo giờ của game, đúng cả khi không có --fixed-fps
		await process_frame
		s -= root.get_process_delta_time()


func _key(code: Key, down: bool, echo := false, letter := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.echo = echo
	e.unicode = letter
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(code: Key, letter := 0) -> void:
	_key(code, true, false, letter)
	await _wait(0.05)
	_key(code, false)
	await _wait(0.05)


func _pic(name_: String) -> void:
	if _args.has("pics"):
		await _wait(0.1)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_args.pics, name_])


func _tone(seconds: float, rate: float, loud := 0.4) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in int(seconds * rate):
		var v := loud * sin(TAU * 440.0 * i / rate)
		out.append(Vector2(v, v))
	return out


func _run() -> void:
	var net := FakeNet.new()
	net.name = "Net"
	root.add_child(net)
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1600, 900)
	root.disable_3d = true # chỉ thử giao diện và tiếng
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _wait(1.0)
	var hud: GameHud = _main.hud
	var chat: ChatBox = _main.chat
	var v := chat.voice
	var p: Player = _main.player
	Settings.values.merge({"bat_noi": true, "do_to_micro": 100}, true)
	net.body = Node3D.new()
	root.add_child(net.body)
	net.body.global_position = p.global_position + Vector3(4, 0, 0)

	if _args.has("back"):
		var layer := CanvasLayer.new()
		layer.layer = -1
		var pic := TextureRect.new()
		pic.texture = ImageTexture.create_from_image(Image.load_from_file(_args.back))
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(pic)
		root.add_child(layer)

	# --- chữ
	_ok("Lúc thường khung chat ẩn", not chat.visible)
	_key(KEY_SLASH, true, false, 47)
	await _wait(0.1)
	_key(KEY_SLASH, true, true, 47)
	_key(KEY_SLASH, false)
	await _wait(0.1)
	_ok("Bấm / thì khung hiện để nhắn", chat.visible and chat.typing and hud.modal == chat and chat._entry.has_focus())
	_ok("Ô nhập không dính dấu /", chat._entry.text == "", chat._entry.text)
	_ok("Khung ở góc trên phải, dưới dòng tiền", chat.position.x + chat.size.x > hud.get_viewport().get_visible_rect().size.x * 0.95 and chat.position.y >= hud.money.position.y + hud.money.size.y, str(chat.get_rect()))
	var spot := p.global_position
	for c in "wmc/":
		await _tap(OS.find_keycode_from_string(c) if c != "/" else KEY_SLASH, c.unicode_at(0))
	_ok("Gõ chữ vào ô, game không nhận phím", chat._entry.text == "wmc/" and hud.modal == chat and not p.crouching and p.global_position.distance_to(spot) < 0.5, chat._entry.text)
	chat._entry.text = "Chào mọi người, mình đang ở Phố Cát Bà"
	await _pic("1-dang-go")
	await _tap(KEY_ENTER)
	_ok("Enter: tin hiện, khung thôi nhận phím", not chat.typing and hud.modal == null and chat.visible and chat._lines.size() == 1 and net.texts.is_empty())
	await _wait(ChatBox.STAY + 0.3)
	_ok("Không ai nhắn nữa thì khung tự ẩn", not chat.visible)
	await _tap(KEY_SLASH, 47)
	await _tap(KEY_ESCAPE)
	_ok("Esc: đóng, không gửi, không mở Cài đặt", not chat.visible and hud.modal == null and chat._lines.size() == 1)
	net.chat_got.emit(7, "Hải Đăng", "Ra [b]bến Bèo[/b] đi\nthuyền\u202e đang chờ")
	await _wait(0.1)
	_ok("Người khác nhắn: khung tự hiện", chat.visible and not chat.typing and hud.modal == null)
	_ok("Chữ lạ bị lọc, không chạy BBCode", "[b]bến Bèo[/b] đi thuyền đang chờ" in chat._log.get_parsed_text(), chat._log.get_parsed_text().split("\n")[-1])
	net.live = true
	chat._submit("qua máy chủ")
	_ok("Đã nối: gửi lên máy chủ, chờ tin về mới hiện", net.texts == ["qua máy chủ"] and chat._lines.size() == 2)
	net.chat_got.emit(1, "Quốc Anh", "qua máy chủ")
	net.chat_got.emit(0, "", "Hải Đăng đã vào")
	_ok("Tin về, lời máy chủ đều hiện", chat._lines.size() == 4 and chat._lines[2][2] == ChatBox.TEAL and chat._lines[3][0] == "")
	for i in 9:
		chat._submit("x")
	_ok("Nhắn dồn dập bị chặn", net.texts.size() <= 5, "%d tin qua" % net.texts.size())
	for i in 80:
		net.chat_got.emit(7, "Hải Đăng", "tin số %d" % i)
	await _wait(0.1)
	_ok("Chỉ nhớ %d tin, khung không dài quá" % ChatBox.KEEP, chat._lines.size() == ChatBox.KEEP and chat.size.y <= 260.0 * chat._u, "%.0f px" % chat.size.y)

	# --- giọng
	var codec := VoiceCodec.new()
	var src := PackedFloat32Array()
	for i in VoiceCodec.FRAME * 10:
		src.append(0.4 * sin(TAU * 440.0 * i / VoiceCodec.RATE))
	var err := 0.0
	var t0 := Time.get_ticks_usec()
	for k in 10:
		var back := VoiceCodec.decode(codec.encode(src.slice(k * VoiceCodec.FRAME, (k + 1) * VoiceCodec.FRAME)))
		for i in VoiceCodec.FRAME:
			err += 0.0 if k == 0 else (back[i].x - src[k * VoiceCodec.FRAME + i]) ** 2
	var snr := 10.0 * log(0.08 * VoiceCodec.FRAME * 9 / err) / log(10.0)
	_ok("Nén rồi giải nén vẫn rõ", snr > 20.0, "tiếng hơn nhiễu %.0f dB, nén + giải %.2f ms mỗi gói 40 ms" % [snr, (Time.get_ticks_usec() - t0) / 10000.0])
	_ok("Mới vào game micro tắt", not v.mic_on)
	await _tap(KEY_QUOTELEFT)
	await _wait(0.5)
	_ok("Bấm một lần rồi thả: micro vẫn bật, có hiện", v.mic_on and v._open and chat.talkers.visible)
	v.talking = true
	v.feed(_tone(1.0, 48000.0), 48000.0)
	_ok("Một giây micro 48 kHz thành 25 gói gửi đi", net.packets.size() == 25, "%d gói, %d byte mỗi gói" % [net.packets.size(), net.packets[0].size()])
	for d in net.packets.slice(0, 8):
		net.voice_got.emit(7, d)
	await process_frame
	_ok("Nghe giọng người khác, hiện tên người nói", v.speaking() == PackedStringArray(["Hải Đăng"]) and v._speakers[7].out != null)
	_ok("Loa đặt ở chỗ người nói", v._speakers[7].global_position.distance_to(net.body.global_position) < 2.0)
	net.voice_got.emit(7, PackedByteArray([1, 2, 3]))
	net.voice_got.emit(7, PackedByteArray())
	_ok("Gói hỏng bị bỏ", v._speakers[7].seq == 7)
	await _pic("2-co-tin")
	await _wait(6.0)
	_ok("Im lặng thì không gửi", _args.has("mic") or not v.talking)
	await _tap(KEY_QUOTELEFT)
	_ok("Bấm lần nữa: micro tắt", not v.mic_on and not v._open)
	_ok("Nói xong thì tên tắt, loa dọn đi", v.speaking().is_empty() and v._speakers.is_empty() and not chat.talkers.visible)
	var had := Settings.on("bat_noi")
	Settings.values.bat_noi = false
	net.voice_got.emit(7, net.packets[0])
	_ok("Tắt voice chat thì không nghe", v._speakers.is_empty())
	Settings.values.bat_noi = had
	_ok("Micro đóng khi không nói", not v._open)
	if _args.has("mic"):
		v.test()
		var ok: bool = await v.tested
		_ok("Micro thật của máy có tiếng, phát lại được", ok and v._test_out.playing, "lỗi mở: %s" % v.failed)
	if _args.has("pics"):
		_main.settings_panel._page = "giong_noi"
		_main.open_settings()
		await _pic("3-cai-dat")
	print("check_chat: %d hỏng" % _bad)
	quit(_bad)
