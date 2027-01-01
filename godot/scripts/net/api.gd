class_name NetApi
extends Node
## Gọi Backend bằng HTTP(S), dữ liệu JSON. Trả về {ok, ...} hoặc {ok: false, error, message}.

var url := ""
var key := "" # chỉ máy chủ game có


func send(method: String, path: String, body := {}, token := "") -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 12.0
	h.use_threads = true
	h.max_redirects = 0
	add_child(h)
	var head := PackedStringArray(["Content-Type: application/json"])
	if token != "":
		head.append("Authorization: Bearer " + token)
	if key != "":
		head.append("X-Server-Key: " + key)
	var way: int = {"GET": HTTPClient.METHOD_GET, "POST": HTTPClient.METHOD_POST, "PUT": HTTPClient.METHOD_PUT}[method]
	var err := h.request(url + path, head, way, "" if method == "GET" else JSON.stringify(body))
	var got := []
	if err == OK:
		got = await h.request_completed
	h.queue_free()
	if got.is_empty() or got[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "network", "message": "Không kết nối được tới máy chủ tài khoản. Kiểm tra mạng rồi thử lại."}
	var v: Variant = JSON.parse_string((got[3] as PackedByteArray).get_string_from_utf8())
	return v if v is Dictionary and v.has("ok") else {"ok": false, "error": "server", "message": "Máy chủ trả lời sai định dạng (%d)." % got[1]}
