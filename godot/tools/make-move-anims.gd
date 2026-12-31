extends SceneTree
## Dựng characters/move.res: động tác chạy, nhảy, lộn người, phanh gấp, rơi, ngồi cho bộ xương của characters/player.glb.
## Tất cả tự đặt: ghi quỹ đạo hông, bàn chân, bàn tay theo thời gian rồi giải khớp gối, khuỷu. Chân đang chạm đất lùi đúng bằng tốc độ chạy nên không trượt.
## Chạy: godot --headless --path . -s res://tools/make-move-anims.gd      Xem: tests/view_move.gd
##
## Hệ trục: x sang TRÁI, y lên, z về trước (m), gốc dưới chân. Góc tính bằng độ.
## hong: hông; h: [chúi tới, quay trái, nghiêng trái] của hông; v: như thế cho vai; dau: như thế cho đầu
## ct, cp: cổ chân trái, phải; mt, mp: chúc mũi bàn chân; nt, np: gập ngón chân; tt, tp: cổ tay so với vai (hệ của vai); kt, kp: hướng khuỷu
## lan: cả người lộn tới quanh hông
const FPS := 30.0
const HIP := 0.931 # cao hông lúc đứng thẳng
const ANKLE := 0.071
const BODY := ["spine_01", "spine_02", "spine_03", "neck_01", "head"]

## Chạy: [m/s, giây một chu kỳ, phần thời gian chân chạm đất, chân đặt trước hông, cao hông, nhún, chúi người, xoay hông, xoay vai, chân cách giữa]
const RUNS := {"chay_cham": [4.2, 0.68, 0.33, 0.37, 0.865, 0.026, 10.0, 7.0, 13.0, 0.085], "chay": [8.5, 0.50, 0.25, 0.42, 0.855, 0.030, 20.0, 11.0, 17.0, 0.065]}
## Chân lúc vung (từ rời đất tới chạm đất): [phần thời gian, z so với hông, cao cổ chân, chúc mũi]
const SWINGS := {"chay_cham": [[0.22, -0.52, 0.40, 88.0], [0.45, -0.20, 0.43, 66.0], [0.68, 0.24, 0.30, 14.0], [0.86, 0.46, 0.17, -10.0]],
	"chay": [[0.16, -0.62, 0.49, 98.0], [0.36, -0.36, 0.60, 98.0], [0.56, 0.12, 0.52, 48.0], [0.74, 0.46, 0.44, 8.0], [0.88, 0.58, 0.24, -8.0]]}
const LIFT := {"chay_cham": [0.21, 52.0], "chay": [0.23, 58.0]} # lúc rời đất: cao cổ chân, chúc mũi
const ARMS := {"chay_cham": [0.20, 0.17], "chay": [0.30, 0.25]} # tay vung tới, vung lui

## Đứng thả lỏng; các động tác ghi phần khác dáng này.
const STAND := {"hong": Vector3(0, 0.915, 0), "h": Vector3.ZERO, "v": Vector3.ZERO, "dau": Vector3.ZERO, "ct": Vector3(0.12, ANKLE, 0), "cp": Vector3(-0.12, ANKLE, 0),
	"mt": 0.0, "mp": 0.0, "nt": 0.0, "np": 0.0, "tt": Vector3(0.10, -0.50, 0.06), "tp": Vector3(-0.10, -0.50, 0.06), "kt": Vector3(0.4, -0.1, -1), "kp": Vector3(-0.4, -0.1, -1), "lan": 0.0, "gt": 0.15, "gp": 0.15}
const MOVES := {
	# Nhảy lúc đang chạy: chân phải đạp, gối trái co lên trước; trên không sải rộng; sắp chạm đất thì chân trái với tới. Có bản đối xứng nhay_chay_p.
	"nhay_chay_t": [1.0, [
		[0.0, {"hong": Vector3(0, 0.93, 0.04), "h": Vector3(10, -8, 0), "v": Vector3(12, 14, 0), "ct": Vector3(0.09, 0.46, 0.34), "mt": 15.0, "cp": Vector3(-0.10, 0.18, -0.50), "mp": 62.0, "np": -30.0, "tt": Vector3(0.10, -0.20, -0.26), "tp": Vector3(0.02, -0.16, 0.34)}],
		[0.16, {"hong": Vector3(0, 1.0, 0.04), "h": Vector3(6, -14, 0), "v": Vector3(8, 18, 0), "ct": Vector3(0.10, 0.62, 0.50), "mt": 10.0, "cp": Vector3(-0.12, 0.42, -0.60), "mp": 82.0, "tt": Vector3(0.24, -0.16, -0.30), "tp": Vector3(-0.04, -0.02, 0.42)}],
		[0.38, {"hong": Vector3(0, 1.0, 0.0), "h": Vector3(8, -14, 0), "v": Vector3(14, 14, 0), "ct": Vector3(0.10, 0.46, 0.62), "mt": -4.0, "cp": Vector3(-0.12, 0.54, -0.56), "mp": 92.0, "tt": Vector3(0.36, -0.12, -0.20), "tp": Vector3(-0.20, -0.08, 0.38)}],
		[0.62, {"hong": Vector3(0, 0.95, -0.04), "h": Vector3(8, -8, 0), "v": Vector3(18, 8, 0), "ct": Vector3(0.10, 0.17, 0.46), "mt": -6.0, "cp": Vector3(-0.12, 0.44, -0.46), "mp": 84.0, "tt": Vector3(0.36, -0.20, -0.06), "tp": Vector3(-0.30, -0.18, 0.26)}],
		[1.0, {"hong": Vector3(0, 0.95, -0.02), "h": Vector3(6, -4, 0), "v": Vector3(16, 4, 0), "ct": Vector3(0.11, 0.12, 0.28), "mt": 6.0, "cp": Vector3(-0.13, 0.30, -0.30), "mp": 60.0, "tt": Vector3(0.38, -0.16, 0.06), "tp": Vector3(-0.38, -0.16, 0.16)}]], false],
	# Rơi cao: hai tay quạt vòng, chân đạp tìm chỗ đứng.
	"roi_cao": [0.8, [], true],
	# Phanh gấp: chân trái chống thẳng ra trước, người ngả ra sau, tay dang giữ thăng bằng.
	"phanh": [0.62, [
		[0.0, {"hong": Vector3(0, 0.84, -0.04), "h": Vector3(4, 0, 0), "v": Vector3(8, 0, 0), "ct": Vector3(0.12, 0.12, 0.30), "mt": -8.0, "cp": Vector3(-0.12, 0.17, -0.34), "mp": 40.0, "np": -28.0, "tt": Vector3(0.18, -0.30, 0.18), "tp": Vector3(-0.18, -0.30, 0.10)}],
		[0.12, {"hong": Vector3(0, 0.74, -0.16), "h": Vector3(-14, -14, 2), "v": Vector3(-8, -22, 4), "dau": Vector3(6, 0, 0), "ct": Vector3(0.14, 0.09, 0.44), "mt": -10.0, "cp": Vector3(-0.17, 0.10, -0.10), "mp": 16.0, "np": -14.0, "tt": Vector3(0.36, -0.20, 0.24), "tp": Vector3(-0.42, -0.22, -0.08), "gt": 0.3, "gp": 0.6}],
		[0.30, {"hong": Vector3(0, 0.75, -0.12), "h": Vector3(-6, -12, 2), "v": Vector3(4, -16, 3), "dau": Vector3(4, 0, 0), "ct": Vector3(0.14, ANKLE, 0.36), "cp": Vector3(-0.17, 0.08, -0.10), "mp": 6.0, "tt": Vector3(0.28, -0.32, 0.22), "tp": Vector3(-0.32, -0.32, 0.02), "gt": 0.3, "gp": 0.6}],
		[0.62, {}]], false],
	# Lộn vai khi rơi từ cao xuống lúc đang chạy: chùng gối, chống tay, cuộn lưng, bật lên chạy tiếp.
	"lan": [0.92, [
		[0.0, {"hong": Vector3(0, 0.74, 0), "h": Vector3(20, 0, 0), "v": Vector3(38, 0, 0), "ct": Vector3(0.12, ANKLE, 0.16), "cp": Vector3(-0.12, 0.12, -0.20), "mp": 24.0, "tt": Vector3(0.10, -0.22, 0.40), "tp": Vector3(-0.10, -0.22, 0.40), "lan": 0.0}],
		[0.14, {"hong": Vector3(0, 0.50, 0.0), "h": Vector3(30, 0, 0), "v": Vector3(66, 14, 0), "dau": Vector3(96, 0, 0), "ct": Vector3(0.12, ANKLE, 0.02), "cp": Vector3(-0.12, 0.12, -0.16), "mp": 30.0, "tt": Vector3(0.04, -0.30, 0.34), "tp": Vector3(-0.02, -0.34, 0.24), "lan": 14.0}],
		[0.30, {"hong": Vector3(0, 0.44, 0), "h": Vector3(10, 0, 0), "v": Vector3(74, 10, 0), "dau": Vector3(122, 10, 0), "ct": Vector3(0.12, 0.16, 0.24), "mt": 24.0, "cp": Vector3(-0.12, 0.18, 0.20), "mp": 30.0, "tt": Vector3(-0.06, -0.22, 0.32), "tp": Vector3(0.06, -0.24, 0.30), "lan": 112.0}],
		[0.46, {"hong": Vector3(0, 0.44, 0), "h": Vector3(6, 0, 0), "v": Vector3(70, 6, 0), "dau": Vector3(116, 6, 0), "ct": Vector3(0.12, 0.18, 0.30), "mt": 20.0, "cp": Vector3(-0.12, 0.18, 0.26), "mp": 20.0, "tt": Vector3(-0.04, -0.26, 0.32), "tp": Vector3(0.04, -0.26, 0.32), "lan": 215.0}],
		[0.62, {"hong": Vector3(0, 0.40, 0), "h": Vector3(6, 0, 0), "v": Vector3(58, 0, 0), "dau": Vector3(60, 0, 0), "ct": Vector3(0.12, 0.14, 0.26), "cp": Vector3(-0.12, 0.12, 0.10), "tt": Vector3(0.08, -0.28, 0.36), "tp": Vector3(-0.08, -0.28, 0.36), "lan": 318.0}],
		[0.76, {"hong": Vector3(0, 0.60, 0.04), "h": Vector3(20, -6, 0), "v": Vector3(44, 0, 0), "dau": Vector3(14, 0, 0), "ct": Vector3(0.12, ANKLE, 0.20), "cp": Vector3(-0.12, 0.13, -0.22), "mp": 34.0, "np": -20.0, "tt": Vector3(0.12, -0.34, 0.20), "tp": Vector3(-0.10, -0.24, 0.30), "lan": 360.0}],
		[0.92, {"hong": Vector3(0, 0.80, 0.04), "h": Vector3(10, -6, 0), "v": Vector3(22, 6, 0), "ct": Vector3(0.10, ANKLE, 0.06), "cp": Vector3(-0.10, 0.24, -0.44), "mp": 60.0, "np": -20.0, "tt": Vector3(0.10, -0.22, -0.14), "tp": Vector3(-0.04, -0.20, 0.28), "lan": 360.0}]], false],
	# Ngồi thấp: hai gối gập, chân trái trước, tay phải tì đầu gối, thở nhẹ.
	"ngoi": [2.4, [], true],
	"ngoi_di": [0.92, [], true],
}
const SIT := {"hong": Vector3(0, 0.44, -0.06), "h": Vector3(12, -8, 0), "v": Vector3(24, 4, 0), "dau": Vector3(2, 0, 0), "ct": Vector3(0.15, ANKLE, 0.20), "cp": Vector3(-0.15, 0.13, -0.17), "mp": 34.0, "np": -32.0,
	"tt": Vector3(0.02, -0.30, 0.36), "tp": Vector3(-0.05, -0.38, 0.28), "gt": 0.45, "gp": 0.5}

var _sk: Skeleton3D
var _path := ""
var _names := [] # xương có track, cha trước con
var _hands: Animation # ngón tay nắm hờ lấy từ động tác "chay" gốc
var _far := 0.0
var _out: AnimationLibrary


func _initialize() -> void:
	var me: Node = load("res://characters/player.glb").instantiate()
	root.add_child(me)
	_sk = me.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = me.find_children("*", "AnimationPlayer", true, false)[0]
	_hands = ap.get_animation("chay_cham")
	_path = str(_hands.track_get_path(0)).get_slice(":", 0)
	for i in _sk.get_bone_count():
		if _sk.get_bone_name(i) != "Root":
			_names.append(_sk.get_bone_name(i))
	_out = AnimationLibrary.new()
	for n: String in RUNS:
		_cycle(n, RUNS[n][1], func(t: float) -> Dictionary: return _run(n, t))
	for n: String in MOVES:
		var m: Array = MOVES[n]
		match n:
			"roi_cao": _cycle(n, m[0], _fall)
			"ngoi": _cycle(n, m[0], _sit)
			"ngoi_di": _cycle(n, m[0], _sneak)
			_: _keyed(n, m)
	print("chân, tay với hụt nhiều nhất %.3f m" % _far)
	print("lưu ", ResourceSaver.save(_out, "res://characters/move.res", ResourceSaver.FLAG_COMPRESS), " ", _out.get_animation_list())
	quit()


func _cycle(n: String, length: float, pose: Callable) -> void:
	var a := _new(length, true)
	var steps := int(ceil(length * 45.0))
	for i in steps + 1:
		_key(a, length * i / steps, _solve(pose.call(fposmod(float(i) / steps, 1.0)), n in ["ngoi", "ngoi_di"]))
	_out.add_animation(n, a)
	print(n, " ", length)


func _keyed(n: String, m: Array) -> void:
	var keys := []
	for k: Array in m[1]:
		keys.append([k[0], STAND.merged(k[1], true)])
	for mirror: bool in [false, true]:
		if mirror and not n.ends_with("_t"):
			break
		var a := _new(m[0], false)
		for i in int(round(m[0] * FPS)) + 1:
			var t := minf(i / FPS, m[0])
			var p := _between(keys, t)
			_key(a, t, _solve(_flip(p) if mirror else p, n in ["lan", "phanh"]))
		_out.add_animation(n.trim_suffix("_t") + "_p" if mirror else n, a)
	print(n, " ", m[0])


# ---------- dáng theo pha ----------

func _run(n: String, t: float) -> Dictionary:
	var r: Array = RUNS[n]
	var sweep: float = r[0] * r[1] * r[2]
	var p := STAND.duplicate()
	var s := sin(TAU * (t - 0.02))
	var c := cos(TAU * (t - r[2] * 0.12)) # 1: chân trái ở trước
	# Người thấp nhất giữa lúc chân chạm đất, cao nhất lúc cả hai chân rời đất.
	p.hong = Vector3(-0.012 * -sin(TAU * t), r[4] - r[5] * cos(2.0 * TAU * (t - r[2] * 0.45)), 0.0)
	p.h = Vector3(r[6] * 0.55, -r[7] * c, 2.5 * s)
	p.v = Vector3(r[6] + 1.5 * cos(2.0 * TAU * t), r[8] * c, -1.5 * s)
	p.dau = Vector3(r[6] * 0.1, 0, 0)
	for left: bool in [true, false]:
		var u := fposmod(t if left else t + 0.5, 1.0)
		var foot := _step(n, u, r, sweep)
		var side := 1.0 if left else -1.0
		p["ct" if left else "cp"] = Vector3(side * r[9], foot.x, foot.y)
		p["mt" if left else "mp"] = foot.z
		p["nt" if left else "np"] = -foot.z * 0.55 if u < r[2] and foot.z > 0.0 else 0.0
		p["gt" if left else "gp"] = 0.06
		# Tay ngược chân: khuỷu gập, nắm tay vung từ ngang hông lên ngang ngực.
		var w := -c if left else c # 1: tay ở trước
		var q := w * 0.5 + 0.5
		var arm: Array = ARMS[n]
		p["tt" if left else "tp"] = Vector3(side * lerpf(0.10, -0.06, q), lerpf(-0.30, 0.0 if n == "chay" else -0.09, q), lerpf(-arm[1], arm[0], q))
		p["kt" if left else "kp"] = Vector3(side * 0.45, lerpf(0.2, -1.0, q), -1.0)
	return p


## Cổ chân ở pha u: x là độ cao, y là z so với gốc, z là góc chúc mũi.
func _step(n: String, u: float, r: Array, sweep: float) -> Vector3:
	var ground: float = r[2]
	var front: float = r[3]
	var up: Array = LIFT[n]
	if u < ground:
		var k := u / ground
		var tip := smoothstep(0.42, 1.0, k)
		var deg := lerpf(-6.0 if n == "chay_cham" else 4.0, 0.0, minf(k * 5.0, 1.0)) + float(up[1]) * tip
		return Vector3(ANKLE + (float(up[0]) - ANKLE) * tip, front - sweep * k, deg)
	var keys := [[0.0, front - sweep, up[0], up[1]]] + (SWINGS[n] as Array) + [[1.0, front, ANKLE + 0.01, -6.0 if n == "chay_cham" else 4.0]]
	var pace := -sweep / ground * (1.0 - ground) # tốc độ lùi của chân lúc chạm đất, để nối mượt
	return _curve(keys, (u - ground) / (1.0 - ground), pace)


static func _curve(keys: Array, t: float, pace: float) -> Vector3:
	var i := 0
	while i < keys.size() - 2 and t > float(keys[i + 1][0]):
		i += 1
	var out := []
	var span := float(keys[i + 1][0]) - float(keys[i][0])
	var x := clampf((t - float(keys[i][0])) / span, 0.0, 1.0)
	for c in [1, 2, 3]:
		var m := []
		for j: int in [i, i + 1]:
			if j == 0 or j == keys.size() - 1:
				m.append(pace * (0.8 if j == 0 else 0.5) if c == 1 else 0.0)
			else:
				m.append((float(keys[j + 1][c]) - float(keys[j - 1][c])) / (float(keys[j + 1][0]) - float(keys[j - 1][0])))
		var a := float(keys[i][c])
		var b := float(keys[i + 1][c])
		var x2 := x * x
		var x3 := x2 * x
		out.append((2 * x3 - 3 * x2 + 1) * a + (x3 - 2 * x2 + x) * span * m[0] + (3 * x2 - 2 * x3) * b + (x3 - x2) * span * m[1])
	return Vector3(out[1], out[0], out[2])


func _fall(t: float) -> Dictionary:
	var p := STAND.duplicate()
	var a := TAU * t
	p.hong = Vector3(0, 0.95, 0)
	p.h = Vector3(10, 6.0 * sin(a), 5.0 * cos(a))
	p.v = Vector3(20 + 4.0 * sin(a), -10.0 * sin(a), 7.0 * sin(a))
	p.dau = Vector3(28, 0, 0) # nhìn xuống chỗ sắp rơi
	p.ct = Vector3(0.17, 0.27 + 0.10 * cos(a), 0.12 + 0.24 * sin(a))
	p.cp = Vector3(-0.17, 0.27 - 0.10 * cos(a), 0.12 - 0.24 * sin(a))
	p.mt = 28.0
	p.mp = 28.0
	p.tt = Vector3(0.40, 0.10 + 0.20 * cos(a), 0.05 + 0.24 * sin(a))
	p.tp = Vector3(-0.40, 0.10 + 0.20 * cos(a + 2.2), 0.05 + 0.24 * sin(a + 2.2))
	p.kt = Vector3(0.3, -1, -0.5)
	p.kp = Vector3(-0.3, -1, -0.5)
	return p


func _sit(t: float) -> Dictionary:
	var p := STAND.merged(SIT, true)
	var b := sin(TAU * t)
	p.hong = (SIT.hong as Vector3) + Vector3(0.004 * b, 0.006 * b, 0)
	p.v = (SIT.v as Vector3) + Vector3(-1.6 * b, 0, 0)
	return p


func _sneak(t: float) -> Dictionary: # đi khom: 1,7 m/s, luôn có một chân chạm đất
	var p := STAND.merged(SIT, true)
	var pace := 1.7 * 0.92
	var c := cos(TAU * (t - 0.05))
	p.hong = Vector3(0.012 * sin(TAU * t), 0.60 - 0.014 * cos(2.0 * TAU * (t - 0.1)), -0.02)
	p.h = Vector3(14, -7.0 * c, 0)
	p.v = Vector3(34, 7.0 * c, 0)
	p.dau = Vector3(6, 0, 0)
	for left: bool in [true, false]:
		var u := fposmod(t if left else t + 0.5, 1.0)
		var side := 1.0 if left else -1.0
		var z := 0.0
		var y := ANKLE
		var deg := 0.0
		const G := 0.56
		var back := 0.40 - pace * G
		if u < G:
			var tip := smoothstep(0.6, 1.0, u / G)
			z = 0.40 - pace * u
			y = ANKLE + 0.10 * tip
			deg = lerpf(-8.0, 0.0, minf(u * 8.0, 1.0)) + 40.0 * tip
		else:
			var k := (u - G) / (1.0 - G)
			var f := _curve([[0.0, back, ANKLE + 0.10, 40.0], [0.45, 0.02, 0.21, 26.0], [0.8, 0.40, 0.14, -8.0], [1.0, 0.40, ANKLE, -8.0]], k, -pace * (1.0 - G))
			z = f.y
			y = f.x
			deg = f.z
		p["ct" if left else "cp"] = Vector3(side * 0.13, y, z)
		p["mt" if left else "mp"] = deg
		p["nt" if left else "np"] = -deg * 0.7 if u < G and deg > 0.0 else 0.0
		p["gt" if left else "gp"] = 0.3
		var w := -c if left else c
		p["tt" if left else "tp"] = Vector3(side * 0.06, -0.32, 0.20 + 0.11 * w)
		p["kt" if left else "kp"] = Vector3(side * 0.6, -0.4, -1)
	return p


static func _flip(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	for e: Array in [["ct", "cp"], ["tt", "tp"], ["kt", "kp"]]:
		out[e[0]] = (p[e[1]] as Vector3) * Vector3(-1, 1, 1)
		out[e[1]] = (p[e[0]] as Vector3) * Vector3(-1, 1, 1)
	for e: Array in [["mt", "mp"], ["nt", "np"], ["gt", "gp"]]:
		out[e[0]] = p[e[1]]
		out[e[1]] = p[e[0]]
	for k: String in ["h", "v", "dau"]:
		out[k] = (p[k] as Vector3) * Vector3(1, -1, -1)
	out.hong = (p.hong as Vector3) * Vector3(-1, 1, 1)
	return out


static func _between(keys: Array, t: float) -> Dictionary:
	var i := 0
	while i < keys.size() - 2 and t > float(keys[i + 1][0]):
		i += 1
	var span := float(keys[i + 1][0]) - float(keys[i][0])
	var x := clampf((t - float(keys[i][0])) / span, 0.0, 1.0)
	var out := {}
	for n: String in keys[0][1]:
		var m := []
		for j: int in [i, i + 1]:
			var v: Variant = keys[j][1][n]
			m.append(v * 0.0 if j == 0 or j == keys.size() - 1 else (keys[j + 1][1][n] - keys[j - 1][1][n]) / (float(keys[j + 1][0]) - float(keys[j - 1][0])))
		var x2 := x * x
		var x3 := x2 * x
		out[n] = keys[i][1][n] * (2 * x3 - 3 * x2 + 1) + m[0] * ((x3 - 2 * x2 + x) * span) + keys[i + 1][1][n] * (3 * x2 - 2 * x3) + m[1] * ((x3 - x2) * span)
	return out


# ---------- giải khớp ----------

func _spot(b: String) -> Vector3:
	return _sk.get_bone_global_rest(_sk.find_bone(b)).origin


static func _turn(v: Vector3) -> Quaternion: # chúi tới, quay trái, nghiêng trái
	return Quaternion(Vector3.UP, deg_to_rad(v.y)) * Quaternion(Vector3.BACK, -deg_to_rad(v.z)) * Quaternion(Vector3.RIGHT, deg_to_rad(v.x))


## Trả về {xương: hướng quay toàn cục so với lúc nghỉ}, "hong": vị trí hông. `plant`: hạ người sao cho điểm thấp nhất vừa chạm đất.
func _solve(m: Dictionary, plant: bool) -> Dictionary:
	var q := {}
	var at := {"pelvis": m.hong}
	var hips := _turn(m.h)
	var chest := _turn(m.v)
	var head := _turn(m.dau)
	q["pelvis"] = hips
	q["spine_01"] = hips.slerp(chest, 0.35)
	q["spine_02"] = hips.slerp(chest, 0.7)
	q["spine_03"] = chest
	q["neck_01"] = chest.slerp(head, 0.5)
	q["head"] = head
	for b: String in BODY:
		at[b] = _on(q, at, b)
	for s: String in ["l", "r"]:
		var left := s == "l"
		var side := 1.0 if left else -1.0
		at["thigh_" + s] = _on(q, at, "thigh_" + s)
		var foot: Vector3 = m["ct" if left else "cp"]
		var pole := hips.slerp(Quaternion.IDENTITY, 0.5) * Vector3(side * float(m["gt" if left else "gp"]), 0.25, 1.0)
		var way := foot - (at["thigh_" + s] as Vector3)
		if way.normalized().dot(Vector3.BACK) > 0.75: # đùi nằm ngang: gối chĩa lên
			pole += Vector3.UP
		_limb(q, ["thigh_" + s, "calf_" + s], at["thigh_" + s], foot, pole, [_spot("thigh_" + s), _spot("calf_" + s), _spot("foot_" + s)], Vector3.BACK)
		at["calf_" + s] = _on(q, at, "calf_" + s)
		at["foot_" + s] = _on(q, at, "foot_" + s)
		# Bàn chân hướng ra trước, hơi xoè như dáng nghỉ của mô hình.
		q["foot_" + s] = Quaternion(Vector3.UP, deg_to_rad(4.0 * side)) * Quaternion(Vector3.RIGHT, deg_to_rad(m["mt" if left else "mp"]))
		q["ball_" + s] = (q["foot_" + s] as Quaternion) * Quaternion(Vector3.RIGHT, deg_to_rad(m["nt" if left else "np"]))
		at["ball_" + s] = _on(q, at, "ball_" + s)
		q["clavicle_" + s] = chest
		at["clavicle_" + s] = _on(q, at, "clavicle_" + s)
		at["upperarm_" + s] = _on(q, at, "upperarm_" + s)
		var fist: Vector3 = (at["upperarm_" + s] as Vector3) + chest * (m["tt" if left else "tp"] as Vector3)
		_limb(q, ["upperarm_" + s, "lowerarm_" + s], at["upperarm_" + s], fist, chest * (m["kt" if left else "kp"] as Vector3), [_spot("upperarm_" + s), _spot("lowerarm_" + s), _spot("hand_" + s)], Vector3.ZERO)
		q["hand_" + s] = q["lowerarm_" + s]
		at["lowerarm_" + s] = _on(q, at, "lowerarm_" + s)
		at["hand_" + s] = _on(q, at, "hand_" + s)
	var tumble := Quaternion(Vector3.RIGHT, deg_to_rad(m.lan))
	for b: String in q:
		q[b] = (tumble * (q[b] as Quaternion)).normalized()
	var hip: Vector3 = m.hong
	if plant:
		var low := INF
		for e: Array in [["foot_l", 0.071], ["foot_r", 0.071], ["ball_l", 0.018], ["ball_r", 0.018], ["calf_l", 0.055], ["calf_r", 0.055], ["pelvis", 0.12], ["spine_02", 0.13], ["spine_03", 0.13], ["neck_01", 0.09], ["head", 0.10], ["hand_l", 0.03], ["hand_r", 0.03]]:
			var p := tumble * ((at[e[0]] as Vector3) - hip)
			var r: float = e[1]
			if (e[0] as String).begins_with("foot"): # gót giày
				p += (q[e[0]] as Quaternion) * Vector3(0, -0.055, -0.05)
				r = 0.016
			elif e[0] == "head":
				p += (q.head as Quaternion) * Vector3(0, 0.09, 0.0)
			low = minf(low, p.y - r)
		hip.y = -low
	q["hong"] = hip
	return q


## Vị trí khớp `b` khi xương cha đã xoay.
func _on(q: Dictionary, at: Dictionary, b: String) -> Vector3:
	var up := _sk.get_bone_name(_sk.get_bone_parent(_sk.find_bone(b)))
	return (at[up] as Vector3) + (q[up] as Quaternion) * (_spot(b) - _spot(up))


## Hai khúc xương từ `from` tới `to`, khớp giữa chĩa về `pole`. `ref`: ba khớp lúc nghỉ; `ahead`: mặt trước của khớp lúc nghỉ (ZERO: theo chỗ đang gập).
func _limb(q: Dictionary, bones: Array, from: Vector3, to: Vector3, pole: Vector3, ref: Array, ahead: Vector3) -> void:
	var a := (ref[1] as Vector3).distance_to(ref[0])
	var b := (ref[2] as Vector3).distance_to(ref[1])
	var line := to - from
	var d := clampf(line.length(), absf(a - b) + 0.05, (a + b) * 0.995)
	if line.length() - d > _far:
		_far = line.length() - d
	line = line.normalized()
	var out := (pole - line * pole.dot(line)).normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var mid := from + line * x + out * sqrt(maxf(a * a - x * x, 0.0))
	var hinge := line.cross(out)
	var was := (ref[2] as Vector3) - (ref[0] as Vector3)
	var hinge0 := was.cross(ahead if ahead != Vector3.ZERO else (ref[1] as Vector3) - (ref[0] as Vector3)).normalized()
	for i in 2:
		var now := (mid - from).normalized() if i == 0 else (from + line * d - mid).normalized()
		var then := ((ref[i + 1] as Vector3) - (ref[i] as Vector3)).normalized()
		var h0 := (hinge0 - then * hinge0.dot(then)).normalized()
		q[bones[i]] = (Basis(now, hinge, now.cross(hinge)) * Basis(then, h0, then.cross(h0)).transposed()).orthonormalized().get_rotation_quaternion()


# ---------- ghi track ----------

func _new(length: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for b: String in _names:
		a.track_set_path(a.add_track(Animation.TYPE_ROTATION_3D), NodePath("%s:%s" % [_path, b]))
	a.track_set_path(a.add_track(Animation.TYPE_POSITION_3D), NodePath(_path + ":pelvis"))
	return a


func _key(a: Animation, t: float, q: Dictionary) -> void:
	for k in _names.size():
		var n: String = _names[k]
		var i := _sk.find_bone(n)
		var up := _sk.get_bone_parent(i)
		var local := _sk.get_bone_rest(i).basis.get_rotation_quaternion()
		if q.has(n):
			var over: Quaternion = (q.get(_sk.get_bone_name(up), Quaternion.IDENTITY) as Quaternion) * _sk.get_bone_global_rest(up).basis.get_rotation_quaternion()
			local = over.inverse() * (q[n] as Quaternion) * _sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
		else: # ngón tay
			var tr := _hands.find_track(NodePath("%s:%s" % [_path, n]), Animation.TYPE_ROTATION_3D)
			if tr >= 0:
				local = _hands.rotation_track_interpolate(tr, 0.0)
		a.rotation_track_insert_key(k, t, local.normalized())
	var h := _sk.find_bone("pelvis")
	a.position_track_insert_key(_names.size(), t, _sk.get_bone_global_rest(_sk.get_bone_parent(h)).affine_inverse() * (q.hong as Vector3))
