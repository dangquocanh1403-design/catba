class_name NetStage
extends RefCounted
## Phía máy chủ của scripts/net/scene.gd: chọn ai dẫn xe NPC cho nhóm người đứng gần nhau, chuyển gói cho đúng người.

const JOIN := 150.0 # m: gần người dẫn hơn mức này thì xem chung
const PART := 210.0 # m: xa hơn thì tự dẫn

var _srv: Node


func _init(s: Node) -> void:
	_srv = s


## Mỗi giây một lần.
func choose() -> void:
	var all := _srv.folk.values().filter(func(p: Dictionary) -> bool: return p.live and p.pos.is_finite() and p.rec.size() > 0) as Array
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.slot < b.slot)
	var by := {}
	for p: Dictionary in all:
		by[p.slot] = p
	for p: Dictionary in all:
		var was: int = p.get("lead", p.slot)
		var away: bool = p.rec[0] == NetProto.AWAY
		p.lead = p.slot
		if away or p.get("carry", false) and was == p.slot:
			continue
		if was != p.slot and by.has(was) and _leads(by[was]) and p.pos.distance_to(by[was].pos) < PART:
			p.lead = was
			continue
		var far := JOIN
		for q: Dictionary in all:
			if q.slot != p.slot and _leads(q) and (was != p.slot or q.slot < p.slot or p.get("carry", false)) and p.pos.distance_to(q.pos) < far:
				far = p.pos.distance_to(q.pos)
				p.lead = q.slot
	for p: Dictionary in all:
		var n := all.filter(func(q: Dictionary) -> bool: return q.slot != p.slot and q.lead == p.slot).size()
		if p.get("told") != [p.lead, n]:
			p.told = [p.lead, n]
			_srv.net.lead_is.rpc_id(_srv._slots[p.slot], p.lead, n)


static func _leads(q: Dictionary) -> bool:
	return q.get("lead", q.slot) == q.slot and q.rec[0] != NetProto.AWAY


func on_npc(who: int, d: PackedByteArray) -> void:
	if not _srv._may(who, "npc") or not _srv.folk[who].live:
		return
	if d.size() < 3 or d.size() > 1200 or d[0] > 1:
		_srv._strike(who, 1.0, "gói NPC sai dạng")
		return
	var p: Dictionary = _srv.folk[who]
	for s: int in p.near:
		var o: int = p.near[s]
		var q: Variant = _srv.folk.get(o)
		if q != null and q.live and (d[0] == 0 and q.get("lead", s) == p.slot or d[0] == 1 and q.pos.distance_to(p.pos) < 200.0):
			_srv.net.npc_is.rpc_id(o, p.slot, d)


func on_do(who: int, slot: int, what: Array) -> void:
	if not _srv._may(who, "npc_do") or not _srv.folk[who].live:
		return
	if not NetScene.sound(what):
		_srv._strike(who, 1.0, "việc NPC sai dạng")
		return
	var p: Dictionary = _srv.folk[who]
	if not p.near.has(slot) or not _srv.folk.has(p.near[slot]):
		return
	if what[0] == "blow" and p.pos.distance_to(_srv.folk[p.near[slot]].pos) > 60.0:
		return
	_srv.net.npc_ask.rpc_id(p.near[slot], p.slot, what)


func on_keep(who: int, on: bool) -> void:
	if _srv._may(who, "npc_do"):
		_srv.folk[who].carry = on
