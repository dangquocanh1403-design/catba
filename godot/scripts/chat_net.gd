class_name ChatNet
extends ChatLink
## Nối chat, voice chat vào autoload `Net` (scripts/net/net.gd, v108). Chưa vào máy chủ (Net.live = false) thì y như ChatLink gốc.

var _net: Node


func _init(net: Node) -> void:
	_net = net
	net.connect("chat_got", func(who: int, name_: String, text: String) -> void: text_in.emit(who, name_, text))
	net.connect("voice_got", _voice)


func online() -> bool:
	return bool(_net.get("live"))


func send_text(text: String) -> void:
	_net.call("send_chat", text)


func send_voice(packet: PackedByteArray) -> void:
	_net.call("send_voice", packet)


func _voice(who: int, packet: PackedByteArray) -> void:
	var body: Node3D = _net.call("person", who)
	if body != null: # người ở xa quá thì máy này không có hình, cũng không nghe
		voice_in.emit(who, str(_net.call("name_of", who)) if _net.has_method("name_of") else "Người chơi", body.global_position, packet)
