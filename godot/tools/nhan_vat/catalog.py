"""Ghi characters/catalog.json: mọi món chọn được trong trình tạo nhân vật. Mỗi make_*.py bổ sung phần của mình qua add()."""
import json, os
from kit import GODOT
PATH = GODOT + "/characters/catalog.json"

def add(key, items):
    c = json.load(open(PATH)) if os.path.exists(PATH) else {}
    c[key] = items
    json.dump(c, open(PATH, "w"), ensure_ascii=False, indent=1, sort_keys=True)

def P(i, ten, may, da, mat, **net):
    return {"id": i, "ten": ten, "may": f"may_{may:02d}", "da": da, "mat": mat, "net": net}

MAT_NAM = [
    P("nam_1", "Hải", 1, "d8a883", "3a2010", may_xech=-.35, mat_to=.1),
    P("nam_2", "Long", 9, "c48f68", "2c180c", mat_vuong=.45, ham_rong=.35, cam_rong=.3, may_cao=-.2, mui_rong=.25, mat_mo=-.25, moi_duoi=.15, may_xech=-.2),
    P("nam_3", "Minh", 10, "e3b793", "4a2a16", mat_trai_xoan=.6, go_ma=-.2, ma_day=-.25, cam_nhon=.25, mui_cao=.35, mui_rong=-.25, mat_to=.3, mieng_rong=-.15),
    P("nam_4", "Tuấn", 12, "d2a07a", "3a2010", mat_dai=.4, go_ma=.45, ma_day=-.4, ham_ha=.2, cam_dai=.3, mui_dai=.25, mui_gu=.2, may_cao=-.25, khoe_mieng=.1, may_xech=-.25),
    P("nam_5", "Bình", 9, "b57f58", "26150a", mat_tron=.6, ma_day=.5, mui_rong=.4, canh_mui=.35, moi_tren=.25, moi_duoi=.3, mat_mo=-.2, tai_to=.2, may_xech=-.3),
    P("nam_6", "Khang", 1, "dcae88", "35200f", mat_kim_cuong=.5, go_ma=.4, thai_duong=-.2, cam_nho=.2, mat_xech=.35, mi_lot=-.4, mui_cao=.2, moi_tren=-.2, may_xech=-.15),
    P("nam_7", "Sơn", 12, "a87350", "24140a", ham_rong=.5, cam_rong=.45, cam_che=.3, may_cao=-.35, may_nho=.35, mui_rong=.35, mui_gu=.25, tran_cao=.2, tuoi=.35, may_xech=-.2),
    P("nam_8", "Phúc", 10, "dfb28e", "5a3a20", mat_trai_tim=.5, cam_nhon=.35, mat_to=.4, mat_cach=.15, mui_chop=-.2, dau_mui=-.2, mieng_rong=-.1, ma_cao=.25),
    P("nam_9", "Anton", 1, "e0b697", "4b6b7a", goc_au=.8, mui_cao=.3, mui_dai=.2, ham_rong=.2, cam_rong=.2, may_xech=-.3),
    P("nam_10", "Marcus", 9, "6b4430", "20120a", goc_phi=.9, moi_tren=.2, moi_duoi=.2, ham_rong=.2, may_xech=-.25),
]
MAT_NU = [
    P("nu_1", "Lan", 6, "dcb08c", "3a2010", mat_trai_xoan=.3, mat_to=.2, moi_duoi=.15),
    P("nu_2", "Mai", 6, "e4bc9b", "4a2a16", mat_trai_tim=.5, cam_nhon=.35, mat_to=.45, mui_rong=-.25, mui_cao=.2, mieng_rong=-.2, moi_tren=.2, moi_duoi=.25),
    P("nu_3", "Ngọc", 1, "d6a680", "35200f", mat_dai=.3, go_ma=.35, ma_day=-.35, mat_xech=.35, mui_cao=.35, mui_dai=.15, ham_rong=-.2, khoe_mieng=.2),
    P("nu_4", "Hoa", 10, "cf9d78", "2c180c", mat_tron=.6, ma_day=.45, mui_rong=.2, canh_mui=.15, mat_to=.15, moi_duoi=.3, khoe_mieng=.25),
    P("nu_5", "Thảo", 5, "d9aa84", "3a2010", mat_kim_cuong=.45, go_ma=.3, mi_lot=-.4, mat_xech=.25, mui_chop=-.2, cam_nho=.2),
    P("nu_6", "Trang", 11, "dfb592", "5a3a20", mat_vuong=.25, ham_rong=.2, cam_rong=.15, mieng_rong=.25, moi_tren=.3, moi_duoi=.35, mat_cach=.2, mui_rong=-.1),
    P("nu_7", "Hạnh", 6, "c08a63", "26150a", tuoi=.4, ma_day=.1, mui_rong=.25, mat_mo=-.2, khoe_mieng=-.1, go_ma=.2),
    P("nu_8", "Linh", 10, "e8c2a4", "4a2a16", mat_trai_xoan=.6, tran_cao=.15, mat_to=.55, bong_mat=.2, mui_cao=.15, dau_mui=-.2, mieng_rong=-.3, moi_tren=.15),
    P("nu_9", "Emma", 1, "e6bfa2", "5b7f8c", goc_au=.8, mui_cao=.25, go_ma=.25, mat_to=.2),
    P("nu_10", "Naomi", 5, "754b34", "20120a", goc_phi=.9, moi_tren=.2, moi_duoi=.2, go_ma=.25),
]

if __name__ == "__main__":
    add("mat_nam", MAT_NAM)
    add("mat_nu", MAT_NU)
    import make_hair as H
    for sex, d in (("nam", "male"), ("nu", "female")):
        add("toc_" + sex, [{"id": "troc", "ten": "Đầu trọc", "bong": 0.0}] + [{"id": n, "ten": l, "tep": f"hair/{d}/{n}.glb", "bong": s} for (x, n), (_, l, s) in H.STY.items() if x == sex])
    add("rau", [{"id": "khong", "ten": "Không râu", "bong": 0.0}, {"id": "chan_rau", "ten": "Chân râu mờ", "bong": .55}] + [{"id": n, "ten": l, "tep": f"beards/{n}.glb", "bong": s} for n, (_, l, s) in H.BEARD.items()])
    add("may", [{"id": f"may_{i:02d}", "ten": f"Kiểu {i}", "tep": "hair/brows/%s/" + f"may_{i:02d}.glb", "anh": f"hair/brows/may_{i:02d}.webp"} for i in range(1, 13)])
