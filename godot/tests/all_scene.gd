extends "res://scripts/main.gd"
## Cảnh đầy đủ cho tests/view_port.gd -- --scene=all: cả map, chỉ dựng hình lúc chụp nên nhanh hơn --shots của main.gd.


func _ready() -> void:
	super()
	set_process(false)
	for c in find_children("*", "CanvasLayer", true, false):
		c.visible = false
