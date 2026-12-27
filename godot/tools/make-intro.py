"""Dựng ảnh intro lúc mở game (textures/intro/logo.webp) từ logo vuông của người dùng.

Chạy từ thư mục godot/:  python tools/make-intro.py đường_dẫn_logo.png
Logo giữ nguyên, nằm giữa, cao bằng màn hình. Hai bên là nền trời, mây kéo dài từ mép logo nên không thấy đường ghép.
"""
import sys

from PIL import Image, ImageFilter

HIGH = 1254  # cạnh logo gốc
WIDE = 2972  # đủ cho màn hình 21:9
EDGE = 80  # số cột ở mép logo dùng để kéo ra (chưa chạm ngôi sao, chữ, nhân vật)
BLEND = 70  # chỗ nền mờ dần sang logo


def main(path: str) -> None:
    logo = Image.open(path).convert("RGB").resize((HIGH, HIGH), Image.LANCZOS)
    side = (WIDE - HIGH) // 2
    flip = Image.Transpose.FLIP_LEFT_RIGHT
    page = Image.new("RGB", (WIDE, HIGH))
    left = logo.crop((0, 0, EDGE, HIGH)).transpose(flip).resize((side, HIGH), Image.BICUBIC)
    right = logo.crop((HIGH - EDGE, 0, HIGH, HIGH)).transpose(flip).resize((side, HIGH), Image.BICUBIC)
    page.paste(left, (0, 0))
    page.paste(right, (side + HIGH, 0))
    page.paste(logo, (side, 0))
    soft = page.filter(ImageFilter.GaussianBlur(14))
    mask = Image.new("L", (HIGH, 1), 255)
    for x in range(BLEND):
        k = x / BLEND
        v = round(255 * k * k * (3 - 2 * k))
        mask.putpixel((x, 0), v)
        mask.putpixel((HIGH - 1 - x, 0), v)
    soft.paste(logo, (side, 0), mask.resize((HIGH, HIGH)))
    soft.save("textures/intro/logo.webp", quality=93, method=5)


main(sys.argv[1])
