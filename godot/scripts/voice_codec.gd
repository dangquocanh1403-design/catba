class_name VoiceCodec
## Nén giọng nói: 16 kHz một kênh, IMA ADPCM 4 bit, khoảng 8 KB mỗi giây. Godot không có sẵn Opus cho script.
## Một gói = 40 ms: [số thứ tự 2 byte][mẫu đầu 2 byte][bước 1 byte][320 byte]. Gói nào cũng tự giải được nên mất gói không hỏng gói sau.

const RATE := 16000
const FRAME := 640 # mẫu mỗi gói
const PACKET := 5 + FRAME / 2
const STEPS: PackedInt32Array = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const TURN: PackedInt32Array = [-1, -1, -1, -1, 2, 4, 6, 8]

var _seq := 0
var _last := 0
var _index := 0


## `s`: đúng FRAME mẫu, -1..1.
func encode(s: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(PACKET)
	out.encode_u16(0, _seq)
	out.encode_s16(2, _last)
	out[4] = _index
	_seq = (_seq + 1) & 0xffff
	var last := _last
	var index := _index
	for i in FRAME:
		var step := STEPS[index]
		var diff := clampi(int(s[i] * 32767.0), -32768, 32767) - last
		var code := 0
		if diff < 0:
			code = 8
			diff = -diff
		var add := step >> 3
		if diff >= step:
			code |= 4
			diff -= step
			add += step
		step >>= 1
		if diff >= step:
			code |= 2
			diff -= step
			add += step
		step >>= 1
		if diff >= step:
			code |= 1
			add += step
		last = clampi(last - add if code & 8 else last + add, -32768, 32767)
		index = clampi(index + TURN[code & 7], 0, 88)
		if i & 1:
			out[5 + (i >> 1)] |= code << 4
		else:
			out[5 + (i >> 1)] = code
	_last = last
	_index = index
	return out


static func seq(packet: PackedByteArray) -> int:
	return packet.decode_u16(0)


static func decode(packet: PackedByteArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	if packet.size() != PACKET:
		return out
	out.resize(FRAME)
	var last := packet.decode_s16(2)
	var index := mini(packet[4], 88)
	for i in FRAME:
		var b := packet[5 + (i >> 1)]
		var code := b >> 4 if i & 1 else b & 15
		var step := STEPS[index]
		var add := step >> 3
		if code & 4:
			add += step
		if code & 2:
			add += step >> 1
		if code & 1:
			add += step >> 2
		last = clampi(last - add if code & 8 else last + add, -32768, 32767)
		index = clampi(index + TURN[code & 7], 0, 88)
		var v := last / 32768.0
		out[i] = Vector2(v, v)
	return out
