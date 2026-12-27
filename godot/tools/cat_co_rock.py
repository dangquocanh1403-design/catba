"""Đá lộ quanh Cát Cò đọc từ ảnh vệ tinh Esri World Imagery (điểm ảnh xám, không ngả xanh lá, không nằm trong bóng tối).
Ghi data/cat_co_rock.u8 (0-255) trên lưới 2,5 m để tools/cat_co.py tô đá đúng chỗ có đá. ESTIMATED (phân loại theo màu).

  python3 tools/cat_co_rock.py mosaic.png   # ảnh ghép đã nắn về lưới game, khung và cỡ điểm ảnh như BOX, PX bên dưới
"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

BOX, PX, OUT = (150.0, -1480.0, 905.0, -740.0), 0.5, 2.5  # x0, z0, x1, z1 (m, tọa độ game)

if __name__ == "__main__":
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
    im = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32)
    r, g, b = [ndimage.gaussian_filter(im[..., k], 1.2) for k in range(3)]
    s = r + g + b + 1
    green = (2 * g - r - b) / s
    rock = np.clip((0.075 - green) / 0.04, 0, 1) * np.clip((s / 3 - 48) / 22, 0, 1)
    k = int(OUT / PX)
    h, w = rock.shape[0] // k, rock.shape[1] // k
    rock = rock[:h * k, :w * k].reshape(h, k, w, k).mean((1, 3))
    (rock * 255).astype("u1").tofile(os.path.join(here, "cat_co_rock.u8"))
    json.dump({"x0": BOX[0], "zTop": BOX[3], "step": OUT, "nx": w, "nz": h, "status": "ESTIMATED: phân loại màu ảnh Esri World Imagery z18"},
              open(os.path.join(here, "cat_co_rock.json"), "w"))
    print("Đá lộ quanh Cát Cò theo ảnh Esri: %.1f ha" % ((rock > 0.5).sum() * OUT * OUT / 1e4))
