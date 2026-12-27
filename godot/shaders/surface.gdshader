shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Khối dựng bằng SurfaceTool: màu theo COLOR (sRGB), thớ bề mặt lấy từ ảnh PBR chiếu theo mặt chính (box mapping).
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/pbr.gdshaderinc"
#include "res://shaders/surface_body.gdshaderinc"
