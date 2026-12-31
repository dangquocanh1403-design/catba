#!/usr/bin/env python3
"""Ghép tranh mẫu treo tường của tiệm Quốc Tattoo -> characters/tattoos/bang_mau.webp (8 cột x 4 hàng, ô 256 px).

Chạy:  python3 tools/bang_mau_xam.py   (Pillow, vài giây). Chạy lại khi đổi hình trong characters/tattoos (nguồn, giấy phép: characters/NGUON.md).
Ba hàng trên: hình mực đen trên giấy ngà. Hàng dưới: hình sáng trên nền đen (biển hiệu, tranh lớn). Thứ tự ô phải khớp scripts/style_shops.gd (_pic).
"""
import os
from PIL import Image, ImageChops

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters", "tattoos")
PAPER = ["rong", "ho", "hoa_hong", "so", "dai_bang", "la_ban", "sen", "oni",
         "samurai", "bach_tuoc", "mandala", "soi", "dao_hoa", "cang", "ran", "canh_tim",
         "su_tu", "rua", "song", "bo_cap", "so_lua", "chu_catba", "trang", "sen_mau"]
DARK = ["dau_rong", "rong", "oni", "ho", "mandala", "sen", "so", "dai_bang"]
TONES = [(238, 229, 208), (231, 220, 196), (243, 238, 225), (222, 208, 182)]
S = 256


def art(name):
    im = Image.open(os.path.join(D, name + ".webp")).convert("RGBA")
    im.thumbnail((S - 44, S - 44), Image.LANCZOS)
    return im


def main():
    out = Image.new("RGB", (S * 8, S * 4), (12, 13, 18))
    for k, n in enumerate(PAPER + DARK):
        im = art(n)
        cell = Image.new("RGB", (S, S), TONES[(k * 3 + k // 8) % 4] if k < 24 else (12, 13, 18))
        at = ((S - im.width) // 2, (S - im.height) // 2)
        if k < 24:
            cell.paste(im, at, im)
        else:  # nét mực thành nét sáng, mảng tô nhạt thành xám
            ink = im.getchannel("A")
            tone = ImageChops.invert(im.convert("L")).point(lambda v: min(255, int(v * 1.25)))
            cell.paste(Image.new("RGB", im.size, (236, 226, 204)), at, ImageChops.multiply(ink, tone))
        out.paste(cell, (k % 8 * S, k // 8 * S))
    out.save(os.path.join(D, "bang_mau.webp"), quality=88)


if __name__ == "__main__":
    main()
