class_name ChatLink
extends RefCounted
## Lớp gửi, nhận của chat và voice chat. Lớp gốc này là bản CHƯA NỐI MÁY CHỦ: không gửi đi đâu, không ai nhận được.
## id 0 = lời của máy chủ.
## Nối máy chủ: viết lớp con ghi đè ba hàm dưới, khi có tin tới thì phát hai tín hiệu, rồi gọi `main.chat.use(link)`. Giao diện, micro, loa không phải sửa. Lớp con đang dùng: scripts/chat_net.gd.
##   - chữ: RPC "reliable"; giọng: RPC "unreliable_ordered" ở kênh riêng (khoảng 25 gói mỗi giây, mỗi gói 325 byte).
##   - Máy chủ tự điền id, tên, vị trí người gửi theo phiên đăng nhập, không lấy từ gói của máy người chơi; tự gọi clean(), Rate, voice_ok() rồi mới chuyển tiếp.
##   - Giọng chỉ chuyển cho người đứng trong HEAR mét quanh người nói. Chữ thì gửi lại cho cả người viết (khi online, máy họ chờ tin về mới hiện); giọng thì không.

signal text_in(id: int, who: String, text: String)
signal voice_in(id: int, who: String, at: Vector3, packet: PackedByteArray)

const LONGEST := 200 # ký tự một tin
const NAME_LONGEST := 24
const HEAR := 35.0 # m: xa hơn thì không nghe thấy nhau


func online() -> bool:
	return false


func send_text(_text: String) -> void:
	pass


func send_voice(_packet: PackedByteArray) -> void:
	pass


## Bỏ xuống dòng, ký tự điều khiển, ký tự đảo chiều chữ; cắt cho vừa.
static func clean(text: String, longest := LONGEST) -> String:
	var out := ""
	for i in mini(text.length(), longest * 4):
		var c := text.unicode_at(i)
		if c < 32 or c == 127 or (c >= 0x80 and c < 0xa0) or c in [0x200b, 0x200e, 0x200f, 0x2028, 0x2029, 0xfeff] or (c >= 0x202a and c <= 0x202e) or (c >= 0x2066 and c <= 0x2069):
			out += " " if c in [9, 10, 13] else ""
		else:
			out += text[i]
	return out.strip_edges().left(longest).strip_edges()


static func voice_ok(packet: PackedByteArray) -> bool:
	return packet.size() == VoiceCodec.PACKET


## Giới hạn tần suất: nhiều nhất `most` lần trong `span` giây. Mỗi người chơi một cái.
class Rate:
	var most: int
	var span: float
	var _times: Array[float] = []

	func _init(most_ := 5, span_ := 10.0) -> void:
		most = most_
		span = span_

	func take(now := Time.get_ticks_msec() / 1000.0) -> bool:
		while not _times.is_empty() and now - _times[0] >= span:
			_times.pop_front()
		if _times.size() >= most:
			return false
		_times.append(now)
		return true
