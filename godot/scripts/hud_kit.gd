class_name HudKit
## Đồ dùng chung của HUD.


## Vẽ hình SVG (khung vuông `box`) ra ảnh rộng `pixels` điểm: nét ở mọi cỡ màn hình, không cần tệp ảnh.
static func svg(body: String, box: float, pixels: float) -> ImageTexture:
	var img := Image.new()
	var text := '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>' % [box, box, box, box, body]
	if img.load_svg_from_string(text, pixels / box) != OK:
		push_error("HUD: không đọc được hình SVG")
	img.fix_alpha_edges()
	return ImageTexture.create_from_image(img)
