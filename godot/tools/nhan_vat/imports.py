"""Ghi sẵn cách nhập (.import) cho ảnh nhân vật: nén VRAM, có mipmap; ảnh *_n là pháp tuyến. Godot điền nốt phần còn lại khi mở dự án."""
import glob, os, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "characters"))
n = 0
for d in ("male", "female", "hair", "beards", "clothing", "accessories", "tattoos", "shared", "fabrics", "thumbs"):
    for f in glob.glob(f"{ROOT}/{d}/**/*.webp", recursive=True) + glob.glob(f"{ROOT}/{d}/**/che_*.png", recursive=True):
        imp = f + ".import"
        if os.path.exists(imp) and "--force" not in sys.argv:
            continue
        b = os.path.splitext(os.path.basename(f))[0]
        nm = b.endswith("_n")
        nm = nm and d != "fabrics"
        raw = d in ("tattoos", "thumbs") or b.startswith("thumb") or b.startswith("che_")  # ghép bằng CPU: để nguyên
        open(imp, "w").write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{os.path.relpath(f, ROOT + '/..')}"

[params]

compress/mode={0 if raw else 2}
compress/high_quality={'true' if d in ('male', 'female') and not nm else 'false'}
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={1 if nm else 2}
compress/channel_pack=0
mipmaps/generate={'false' if raw else 'true'}
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border={'false' if b.endswith(('mat_na', '_orm')) else 'true'}
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
''')
        n += 1
print(n, "tệp .import mới")
