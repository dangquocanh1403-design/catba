class_name Voice
extends Node
## Voice chat: micro -> 16 kHz -> nén (voice_codec.gd) -> ChatLink, và chiều ngược lại ra loa 3D đặt ở chỗ người nói (xa nhỏ dần).
## Micro chỉ mở khi bấm phím nói, khi bật "nói không cần giữ phím", hoặc khi nghe thử trong Cài đặt; thôi nói REST giây thì đóng hẳn.

signal tested(ok: bool) # nghe thử xong phần thu

const REST := 20.0 # giây giữ micro mở sau câu cuối, để câu kế không mất tiếng đầu
const LOUD := 0.02 # độ to (RMS) coi là đang nói, khi không cần giữ phím
const HANG := 0.45 # giây im lặng mới coi là nói xong câu
const TEST := 3.0 # giây thu khi nghe thử
const BUFFER := 0.4 # giây tiếng chờ nhiều nhất ở loa, quá thì bỏ bớt để không trễ dần
const LEAD := 0.1 # giây đệm đầu câu, bù gói tới không đều

var link := ChatLink.new()
var can_talk := Callable() # main.gd gán: lúc này có được nhận phím nói không
var talking := false
var level := 0.0 # độ to hiện tại của micro 0..1, để vẽ
var failed := false # không mở được micro
var _open := false
var _rest := 0.0
var _hang := 0.0
var _codec := VoiceCodec.new()
var _mono := PackedFloat32Array() # mẫu 16 kHz chờ đủ một gói
var _sum := 0.0
var _count := 0
var _phase := 0.0
var _test_left := 0.0
var _test_data := PackedByteArray()
var _test_out: AudioStreamPlayer
var _speakers := {} # id -> Speaker


class Speaker:
	extends AudioStreamPlayer3D
	var who := ""
	var left := 0.0 # giây còn hiện là đang nói
	var idle := 0.0
	var seq := -1
	var out: AudioStreamGeneratorPlayback

	func _init() -> void:
		var g := AudioStreamGenerator.new()
		g.mix_rate = VoiceCodec.RATE
		g.buffer_length = BUFFER
		stream = g
		bus = "GiongNoi"
		unit_size = 6.0
		max_distance = ChatLink.HEAR + 8.0 # camera đứng sau lưng người chơi
		doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED

	func hear(packet: PackedByteArray) -> void:
		if out == null:
			play()
			out = get_stream_playback()
		if out == null:
			return
		var s := VoiceCodec.seq(packet)
		var gap := ((s - seq) & 0xffff) if seq >= 0 else 1
		var fresh := left <= 0.0
		if not fresh and (gap == 0 or gap > 0x8000):
			return # gói tới muộn hoặc trùng
		seq = s
		var quiet := int(LEAD * VoiceCodec.RATE) if fresh else VoiceCodec.FRAME * clampi(gap - 1, 0, 3) # đầu câu, hoặc gói bị mất
		left = 0.35
		idle = 0.0
		if out.get_frames_available() < quiet + VoiceCodec.FRAME:
			return
		if quiet > 0:
			var none := PackedVector2Array()
			none.resize(quiet)
			out.push_buffer(none)
		out.push_buffer(VoiceCodec.decode(packet))


func _ready() -> void:
	use(link)
	_test_out = AudioStreamPlayer.new()
	_test_out.bus = "GiongNoi"
	add_child(_test_out)


func use(l: ChatLink) -> void:
	if link.voice_in.is_connected(_heard):
		link.voice_in.disconnect(_heard)
	link = l
	link.voice_in.connect(_heard)
	for s: Speaker in _speakers.values():
		s.queue_free()
	_speakers.clear()


## Tên những người đang nói gần đây.
func speaking() -> PackedStringArray:
	var out := PackedStringArray()
	for s: Speaker in _speakers.values():
		if s.left > 0.0:
			out.append(s.who)
	return out


func test() -> void:
	_test_out.stop()
	_test_data = PackedByteArray()
	_test_left = TEST


func testing() -> bool:
	return _test_left > 0.0


func _heard(id: int, who: String, at: Vector3, packet: PackedByteArray) -> void:
	if not Settings.on("bat_noi") or not ChatLink.voice_ok(packet):
		return
	var s: Speaker = _speakers.get(id)
	if s == null:
		s = Speaker.new()
		add_child(s)
		_speakers[id] = s
	s.who = ChatLink.clean(who, ChatLink.NAME_LONGEST)
	s.global_position = at + Vector3.UP * 1.6
	s.hear(packet)


func _process(delta: float) -> void:
	for id: int in _speakers.keys():
		var s: Speaker = _speakers[id]
		s.left -= delta
		s.idle += delta
		if s.idle > 5.0:
			s.queue_free()
			_speakers.erase(id)
	var on := Settings.on("bat_noi")
	var allowed: bool = on and get_window().has_focus() and (not can_talk.is_valid() or can_talk.call())
	var hands_free := on and Settings.on("noi_tu_dong")
	var held := allowed and Input.is_action_pressed("noi")
	_rest = REST if held or hands_free or testing() else _rest - delta
	if (_rest > 0.0) != _open:
		_mic(_rest > 0.0)
	if _open:
		_listen()
	if testing():
		_test_left -= delta
		if not testing():
			_play_test()
	_hang -= delta
	talking = not failed and not testing() and (held or hands_free and allowed and _hang > 0.0)
	if not _open:
		level = 0.0


func _mic(on: bool) -> void:
	_open = on
	if on:
		var want: String = Settings.values.micro
		AudioServer.set_input_device(want if want in AudioServer.get_input_device_list() else "Default")
	failed = AudioServer.set_input_device_active(on) != OK and on
	_mono.clear()
	_count = 0
	_sum = 0.0


## Đổi micro trong Cài đặt: mở lại bằng cái mới.
func change_mic() -> void:
	if _open:
		_mic(false)


func _listen() -> void:
	var n := AudioServer.get_input_frames_available()
	if n <= 0:
		return
	feed(AudioServer.get_input_frames(n), AudioServer.get_input_mix_rate())


## Nhận tiếng thô từ micro (tests/check_chat.gd cũng bơm tiếng giả vào đây), hạ về 16 kHz bằng cách lấy trung bình.
func feed(frames: PackedVector2Array, rate: float) -> void:
	var gain := Settings.number("do_to_micro") / 100.0
	var ratio := VoiceCodec.RATE / rate
	for f in frames:
		_sum += (f.x + f.y) * 0.5
		_count += 1
		_phase += ratio
		if _phase >= 1.0:
			_phase -= 1.0
			_mono.append(clampf(_sum / _count * gain, -1.0, 1.0))
			_sum = 0.0
			_count = 0
	while _mono.size() >= VoiceCodec.FRAME:
		_frame(_mono.slice(0, VoiceCodec.FRAME))
		_mono = _mono.slice(VoiceCodec.FRAME)


func _frame(s: PackedFloat32Array) -> void:
	var power := 0.0
	for v in s:
		power += v * v
	var loud := sqrt(power / s.size())
	level = maxf(clampf(loud * 5.0, 0.0, 1.0), level * 0.7)
	if loud > LOUD:
		_hang = HANG
	if testing():
		_test_data.append_array(_codec.encode(s))
	elif talking:
		var packet := _codec.encode(s)
		if link.online():
			link.send_voice(packet)


## Phát lại đúng tiếng mà người khác sẽ nghe: đã hạ tần số, đã nén và giải nén.
func _play_test() -> void:
	_test_left = 0.0
	var pcm := PackedByteArray()
	var top := 0.0
	for i in _test_data.size() / VoiceCodec.PACKET:
		for v in VoiceCodec.decode(_test_data.slice(i * VoiceCodec.PACKET, (i + 1) * VoiceCodec.PACKET)):
			var at := pcm.size()
			pcm.resize(at + 2)
			pcm.encode_s16(at, int(v.x * 32767.0))
			top = maxf(top, absf(v.x))
	var ok := top > 0.01
	if ok:
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = VoiceCodec.RATE
		w.data = pcm
		_test_out.stream = w
		_test_out.play()
	tested.emit(ok)


func _exit_tree() -> void:
	if _open:
		AudioServer.set_input_device_active(false)
