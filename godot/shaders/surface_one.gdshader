shader_type spatial;
#define PBR_FAST // mức Cao đổi thành PBR_SHARP (scripts/pbr.gd): lọc ảnh dị hướng, khúc xạ nước
// Như surface.gdshader nhưng chỉ vẽ mặt trước (nhẹ hơn khoảng 20 % khung hình ở khu trung tâm). Khối dựng bằng SurfaceTool: màu theo COLOR (sRGB), thớ bề mặt lấy từ ảnh PBR chiếu theo mặt chính (box mapping).
render_mode cull_back, diffuse_burley;
#include "res://shaders/pbr.gdshaderinc"
#include "res://shaders/surface_body.gdshaderinc"
