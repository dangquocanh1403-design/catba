class_name NetWorld
extends Node
## Vài số chung của cả thế giới, máy chủ ghi, MultiplayerSynchronizer chép tới mọi người đã vào game.

var clock := 0.0 # giờ game, giây unix (DayNight.clock)
var uptime := 0.0 # giây máy chủ đã chạy: lịch xe buýt, người đi bộ tính theo số này
var online := 0
var most := 0
var fresh := 0 # ms lúc nhận lần cuối
var sync: MultiplayerSynchronizer


func _init() -> void:
	name = "World"
	sync = MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.root_path = NodePath("..")
	sync.replication_interval = 2.0
	sync.public_visibility = false
	var c := SceneReplicationConfig.new()
	for p: String in ["clock", "uptime", "online", "most"]:
		var path := NodePath(".:" + p)
		c.add_property(path)
		c.property_set_spawn(path, false)
		c.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = c
	sync.synchronized.connect(func() -> void: fresh = Time.get_ticks_msec())
	add_child(sync)
