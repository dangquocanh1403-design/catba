extends Node
## Hệ tọa độ dùng chung cho toàn bộ bản Godot (autoload "Geo").
##
## Chuỗi chuyển đổi duy nhất: WGS84 (EPSG:4326) -> UTM 48N (EPSG:32648) -> tọa độ game -> Godot.
## - Tọa độ game (giống bản web): x = Đông, z = Bắc, đơn vị mét, gốc (ORIGIN_E, ORIGIN_N).
## - Godot: X = Đông, Y = lên, Z = -Bắc (Godot coi -Z là phía trước).
## Gốc phải trùng MAP_ORIGIN trong src/game/mapConfig.ts; tools/export-godot.mjs kiểm tra điều này.

const ORIGIN_E := 713212.3122 # UTM Đông của gốc (m)
const ORIGIN_N := 2293338.518 # UTM Bắc của gốc (m)
const UTC_OFFSET_HOURS := 7 # giờ Việt Nam

# Phép chiếu Krüger bậc 6 (giống scripts/lib/geo.mjs của bản web).
const _A := 6378137.0
const _F := 1.0 / 298.257223563
const _K0 := 0.9996
const _CM := 105.0 * PI / 180.0 # kinh tuyến trục 105°E
var _n: float
var _a_rect: float
var _alpha: Array[float] = []
var _beta: Array[float] = []
var _delta: Array[float] = []


func _init() -> void:
	var n := _F / (2.0 - _F)
	_n = n
	_a_rect = _A / (1.0 + n) * (1.0 + pow(n, 2) / 4.0 + pow(n, 4) / 64.0 + pow(n, 6) / 256.0)
	_alpha = [
		n / 2 - 2 * pow(n, 2) / 3 + 5 * pow(n, 3) / 16 + 41 * pow(n, 4) / 180 - 127 * pow(n, 5) / 288 + 7891 * pow(n, 6) / 37800,
		13 * pow(n, 2) / 48 - 3 * pow(n, 3) / 5 + 557 * pow(n, 4) / 1440 + 281 * pow(n, 5) / 630 - 1983433 * pow(n, 6) / 1935360,
		61 * pow(n, 3) / 240 - 103 * pow(n, 4) / 140 + 15061 * pow(n, 5) / 26880 + 167603 * pow(n, 6) / 181440,
		49561 * pow(n, 4) / 161280 - 179 * pow(n, 5) / 168 + 6601661 * pow(n, 6) / 7257600,
		34729 * pow(n, 5) / 80640 - 3418889 * pow(n, 6) / 1995840,
		212378941 * pow(n, 6) / 319334400,
	]
	_beta = [
		n / 2 - 2 * pow(n, 2) / 3 + 37 * pow(n, 3) / 96 - pow(n, 4) / 360 - 81 * pow(n, 5) / 512 + 96199 * pow(n, 6) / 604800,
		pow(n, 2) / 48 + pow(n, 3) / 15 - 437 * pow(n, 4) / 1440 + 46 * pow(n, 5) / 105 - 1118711 * pow(n, 6) / 3870720,
		17 * pow(n, 3) / 480 - 37 * pow(n, 4) / 840 - 209 * pow(n, 5) / 4480 + 5569 * pow(n, 6) / 90720,
		4397 * pow(n, 4) / 161280 - 11 * pow(n, 5) / 504 - 830251 * pow(n, 6) / 7257600,
		4583 * pow(n, 5) / 161280 - 108847 * pow(n, 6) / 3991680,
		20648693 * pow(n, 6) / 638668800,
	]
	_delta = [
		2 * n - 2 * pow(n, 2) / 3 - 2 * pow(n, 3) + 116 * pow(n, 4) / 45 + 26 * pow(n, 5) / 45 - 2854 * pow(n, 6) / 675,
		7 * pow(n, 2) / 3 - 8 * pow(n, 3) / 5 - 227 * pow(n, 4) / 45 + 2704 * pow(n, 5) / 315 + 2323 * pow(n, 6) / 945,
		56 * pow(n, 3) / 15 - 136 * pow(n, 4) / 35 - 1262 * pow(n, 5) / 105 + 73814 * pow(n, 6) / 2835,
		4279 * pow(n, 4) / 630 - 332 * pow(n, 5) / 35 - 399572 * pow(n, 6) / 14175,
		4174 * pow(n, 5) / 315 - 144838 * pow(n, 6) / 6237,
		601676 * pow(n, 6) / 22275,
	]


## Lưu ý độ chính xác: Vector2/Vector3 của Godot là số thực 32 bit (sai số 0,25 m ở giá trị UTM ~2,3 triệu),
## nên UTM và kinh-vĩ độ luôn đi bằng PackedFloat64Array [a, b] (64 bit). Tọa độ game (< 20 km) mới đổi sang Vector.

## Tọa độ game [x Đông, z Bắc] -> vị trí Godot ở độ cao y.
static func game_to_godot(game: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(game.x, y, -game.y)


static func godot_to_game(p: Vector3) -> Vector2:
	return Vector2(p.x, -p.z)


static func utm_to_game(utm: PackedFloat64Array) -> PackedFloat64Array:
	return PackedFloat64Array([utm[0] - ORIGIN_E, utm[1] - ORIGIN_N])


static func game_to_utm(game: PackedFloat64Array) -> PackedFloat64Array:
	return PackedFloat64Array([game[0] + ORIGIN_E, game[1] + ORIGIN_N])


## [kinh độ, vĩ độ] (độ) -> [Đông, Bắc] UTM 48N (m).
func lonlat_to_utm(lonlat: PackedFloat64Array) -> PackedFloat64Array:
	var phi := deg_to_rad(lonlat[1])
	var dl := deg_to_rad(lonlat[0]) - _CM
	var c := 2.0 * sqrt(_n) / (1.0 + _n)
	var t := sinh(atanh(sin(phi)) - c * atanh(c * sin(phi)))
	var xi_p := atan2(t, cos(dl))
	var eta_p := asinh(sin(dl) / sqrt(t * t + cos(dl) * cos(dl)))
	var xi := xi_p
	var eta := eta_p
	for i in 6:
		var j := 2.0 * (i + 1)
		xi += _alpha[i] * sin(j * xi_p) * cosh(j * eta_p)
		eta += _alpha[i] * cos(j * xi_p) * sinh(j * eta_p)
	return PackedFloat64Array([500000.0 + _K0 * _a_rect * eta, _K0 * _a_rect * xi])


## [Đông, Bắc] UTM 48N (m) -> [kinh độ, vĩ độ] (độ).
func utm_to_lonlat(utm: PackedFloat64Array) -> PackedFloat64Array:
	var xi := utm[1] / (_K0 * _a_rect)
	var eta := (utm[0] - 500000.0) / (_K0 * _a_rect)
	var xi_p := xi
	var eta_p := eta
	for i in 6:
		var j := 2.0 * (i + 1)
		xi_p -= _beta[i] * sin(j * xi) * cosh(j * eta)
		eta_p -= _beta[i] * cos(j * xi) * sinh(j * eta)
	var chi := asin(sin(xi_p) / cosh(eta_p))
	var phi := chi
	for i in 6:
		phi += _delta[i] * sin(2.0 * (i + 1) * chi)
	var lam := _CM + atan2(sinh(eta_p), cos(xi_p))
	return PackedFloat64Array([rad_to_deg(lam), rad_to_deg(phi)])


func game_to_lonlat(game: PackedFloat64Array) -> PackedFloat64Array:
	return utm_to_lonlat(game_to_utm(game))


func lonlat_to_game(lonlat: PackedFloat64Array) -> PackedFloat64Array:
	return utm_to_game(lonlat_to_utm(lonlat))
