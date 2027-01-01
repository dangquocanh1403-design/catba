class_name NetLink
## Lớp vận chuyển. Muốn đổi ENet sang WebSocket, Steam... chỉ viết lại hai hàm này, phần còn lại dùng MultiplayerPeer chung.
## Kênh: 0 việc quan trọng (đủ, đúng thứ tự), 1 vị trí, 2 chat, 3 giọng nói.

const CHANNELS := 4


static func listen(port: int, bind: String, most: int, cert := "", key := "") -> Array:
	var p := ENetMultiplayerPeer.new()
	p.set_bind_ip(bind)
	var err := p.create_server(port, most, CHANNELS)
	if err == OK and cert != "":
		var k := CryptoKey.new()
		var c := X509Certificate.new()
		err = k.load(key)
		if err == OK:
			err = c.load(cert)
		if err == OK:
			err = p.host.dtls_server_setup(TLSOptions.server(k, c))
	return [p, err]


static func reach(host: String, port: int, dtls := false) -> Array:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(host, port, CHANNELS)
	if err == OK and dtls:
		err = p.host.dtls_client_setup(host, TLSOptions.client())
	return [p, err]


## Mất mạng thì báo trong khoảng 5 tới 10 giây thay vì 30.
static func patience(p: MultiplayerPeer, who: int) -> void:
	if p is ENetMultiplayerPeer:
		var e := (p as ENetMultiplayerPeer).get_peer(who)
		if e:
			e.set_timeout(32, 5000, 10000)


static func address(p: MultiplayerPeer, who: int) -> String:
	if p is ENetMultiplayerPeer:
		var e := (p as ENetMultiplayerPeer).get_peer(who)
		if e:
			return e.get_remote_address()
	return ""


static func cut(p: MultiplayerPeer, who: int) -> void:
	if p is ENetMultiplayerPeer:
		var e := (p as ENetMultiplayerPeer).get_peer(who)
		if e:
			e.peer_disconnect_later()
