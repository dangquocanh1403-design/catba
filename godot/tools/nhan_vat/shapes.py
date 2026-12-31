"""Danh sách nét mặt, dáng người chỉnh được. Mỗi nét có tên, và các target MakeHuman (CC0) cho chiều trừ, chiều cộng.
Dùng chung cho dump_body.py (xuất tọa độ) và make_*.py (xuất GLB)."""

def lr(d, t):  # target có hai bên trái, phải
    return [f"{d}/l-{t}", f"{d}/r-{t}"]

# tên: (chiều trừ {target: hệ số}, chiều cộng {target: hệ số}). Hệ số đã giới hạn để mặt không méo.
def T(ts, k=1.0):
    return {t: k for t in ts}

FACE = {
    # hình dáng khuôn mặt
    "mat_tron": ({}, T(["head/head-round"], .85)), "mat_trai_xoan": ({}, T(["head/head-oval"], .8)),
    "mat_vuong": ({}, T(["head/head-square"], .75)), "mat_dai": ({}, T(["head/head-rectangular"], .75)),
    "mat_trai_tim": ({}, T(["head/head-invertedtriangular"], .8)), "mat_kim_cuong": ({}, T(["head/head-diamond"], .8)),
    "dau_rong": (T(["head/head-scale-horiz-decr"], .55), T(["head/head-scale-horiz-incr"], .55)),
    "dau_cao": (T(["head/head-scale-vert-decr"], .5), T(["head/head-scale-vert-incr"], .5)),
    "mat_beo": (T(["head/head-fat-decr"], .8), T(["head/head-fat-incr"], .8)),
    # trán
    "tran_cao": (T(["forehead/forehead-scale-vert-decr"], .8), T(["forehead/forehead-scale-vert-incr"], .8)),
    "tran_nho": (T(["forehead/forehead-trans-backward"], .8), T(["forehead/forehead-trans-forward"], .8)),
    "thai_duong": (T(["forehead/forehead-temple-decr"], .9), T(["forehead/forehead-temple-incr"], .9)),
    # gò má
    "go_ma": (T(lr("cheek", "cheek-bones-decr"), .9), T(lr("cheek", "cheek-bones-incr"), .9)),
    "ma_day": (T(lr("cheek", "cheek-volume-decr"), .9), T(lr("cheek", "cheek-volume-incr"), .9)),
    "ma_cao": (T(lr("cheek", "cheek-trans-down"), .8), T(lr("cheek", "cheek-trans-up"), .8)),
    # xương hàm, cằm
    "ham_rong": (T(["chin/chin-bones-decr"], .9), T(["chin/chin-bones-incr"], .9)),
    "ham_ha": (T(["chin/chin-jaw-drop-decr"], .6), T(["chin/chin-jaw-drop-incr"], .6)),
    "cam_rong": (T(["chin/chin-width-decr"], .8), T(["chin/chin-width-incr"], .8)),
    "cam_dai": (T(["chin/chin-height-decr"], .8), T(["chin/chin-height-incr"], .8)),
    "cam_nho": (T(["chin/chin-prominent-decr"], .8), T(["chin/chin-prominent-incr"], .8)),
    "cam_nhon": ({}, T(["chin/chin-triangle"], .8)), "cam_che": ({}, T(["chin/chin-cleft-incr"], .9)),
    # mắt
    "mat_to": (T(lr("eyes", "eye-scale-decr"), .55), T(lr("eyes", "eye-scale-incr"), .55)),
    "mat_mo": (T(lr("eyes", "eye-height1-decr") + lr("eyes", "eye-height2-decr") + lr("eyes", "eye-height3-decr"), .5),
               T(lr("eyes", "eye-height1-incr") + lr("eyes", "eye-height2-incr") + lr("eyes", "eye-height3-incr"), .6)),
    "mat_cach": (T(lr("eyes", "eye-trans-in"), .6), T(lr("eyes", "eye-trans-out"), .6)),
    "mat_cao": (T(lr("eyes", "eye-trans-down"), .6), T(lr("eyes", "eye-trans-up"), .6)),
    "mat_xech": (T(lr("eyes", "eye-corner2-down"), .9), T(lr("eyes", "eye-corner2-up"), .9)),
    "mi_lot": (T(lr("eyes", "eye-eyefold-up"), .8), T(lr("eyes", "eye-eyefold-down"), .8)),
    "bong_mat": (T(lr("eyes", "eye-bag-decr"), .9), T(lr("eyes", "eye-bag-incr"), .9)),
    # lông mày
    "may_cao": (T(["eyebrows/eyebrows-trans-down"], .8), T(["eyebrows/eyebrows-trans-up"], .8)),
    "may_xech": (T(["eyebrows/eyebrows-angle-down"], .8), T(["eyebrows/eyebrows-angle-up"], .8)),
    "may_nho": (T(["eyebrows/eyebrows-trans-backward"], .8), T(["eyebrows/eyebrows-trans-forward"], .8)),
    # mũi
    "mui_rong": (T(["nose/nose-scale-horiz-decr"], .7), T(["nose/nose-scale-horiz-incr"], .7)),
    "mui_dai": (T(["nose/nose-scale-vert-decr"], .6), T(["nose/nose-scale-vert-incr"], .6)),
    "mui_cao": (T(["nose/nose-scale-depth-decr"], .6), T(["nose/nose-scale-depth-incr"], .6)),
    "mui_gu": (T(["nose/nose-curve-concave"], .8), T(["nose/nose-hump-incr"], .8)),
    "mui_chop": (T(["nose/nose-point-down"], .8), T(["nose/nose-point-up"], .8)),
    "dau_mui": (T(["nose/nose-point-width-decr"], .8), T(["nose/nose-point-width-incr"], .8)),
    "canh_mui": (T(["nose/nose-nostrils-width-decr"], .8), T(["nose/nose-nostrils-width-incr"], .8)),
    # miệng
    "mieng_rong": (T(["mouth/mouth-scale-horiz-decr"], .7), T(["mouth/mouth-scale-horiz-incr"], .7)),
    "moi_tren": (T(["mouth/mouth-upperlip-volume-decr", "mouth/mouth-upperlip-height-decr"], .7), T(["mouth/mouth-upperlip-volume-incr", "mouth/mouth-upperlip-height-incr"], .7)),
    "moi_duoi": (T(["mouth/mouth-lowerlip-volume-decr", "mouth/mouth-lowerlip-height-decr"], .7), T(["mouth/mouth-lowerlip-volume-incr", "mouth/mouth-lowerlip-height-incr"], .7)),
    "mieng_cao": (T(["mouth/mouth-trans-down"], .6), T(["mouth/mouth-trans-up"], .6)),
    "khoe_mieng": (T(["mouth/mouth-angles-down"], .8), T(["mouth/mouth-angles-up"], .8)),
    # tai
    "tai_to": (T(lr("ears", "ear-scale-decr"), .7), T(lr("ears", "ear-scale-incr"), .7)),
    "tai_venh": (T(lr("ears", "ear-wing-decr"), .9), T(lr("ears", "ear-wing-incr"), .7)),
    "dai_tai": (T(lr("ears", "ear-lobe-decr"), .9), T(lr("ears", "ear-lobe-incr"), .9)),
}
# Nét cử động (chớp mắt, cười), không hiện trong bảng chỉnh.
LIVE = {"chop_mat": ({}, T(["expression/units/asian/eye-left-closure", "expression/units/asian/eye-right-closure"])),
        "cuoi": ({}, {"expression/units/asian/mouth-corner-puller": .55})}

BODY = {
    "vai": ({**T(["torso/measure-shoulder-dist-decr"], .9)}, {**T(["torso/measure-shoulder-dist-incr"], .9), **T(["torso/torso-vshape-incr"], .25)}),
    "nguc": (T(["torso/torso-scale-depth-decr"], .35), {**T(["torso/torso-muscle-pectoral-incr"], .6), **T(["torso/torso-scale-depth-incr"], .3)}),
    "eo": (T(["torso/measure-waist-circ-decr"], .6), T(["torso/measure-waist-circ-incr"], .7)),
    "bung": (T(["stomach/stomach-tone-incr"], .8), {**T(["stomach/stomach-pregnant-incr"], .35), **T(["stomach/stomach-tone-decr"], .4)}),
    "hong": (T(["hip/hip-scale-horiz-decr"], .5), T(["hip/hip-scale-horiz-incr"], .5)),
    "mong": (T(["buttocks/buttocks-volume-decr"], .8), T(["buttocks/buttocks-volume-incr"], .8)),
    "bap_tay": ({**T(lr("arms", "upperarm-muscle-decr") + lr("arms", "lowerarm-muscle-decr"), .7)},
                {**T(lr("arms", "upperarm-muscle-incr") + lr("arms", "lowerarm-muscle-incr") + lr("arms", "upperarm-shoulder-muscle-incr"), .7)}),
    "bap_chan": ({**T(lr("legs", "upperleg-muscle-decr") + lr("legs", "lowerleg-muscle-decr"), .7)},
                 {**T(lr("legs", "upperleg-muscle-incr") + lr("legs", "lowerleg-muscle-incr"), .7)}),
    "co_to": (T(["neck/neck-scale-horiz-decr", "neck/neck-scale-depth-decr"], .4), T(["neck/neck-scale-horiz-incr", "neck/neck-scale-depth-incr"], .5)),
    "chan_dai": (T(["legs/upperlegs-height-decr", "legs/lowerlegs-height-decr"], .3), T(["legs/upperlegs-height-incr", "legs/lowerlegs-height-incr"], .3)),
}
# Trục lớn (macro) của MakeHuman: (giá trị trừ, giá trị cộng); None = không có chiều đó.
MACRO = {
    "can_nang": ("weight", .12, .95), "co_bap": ("muscle", .15, .97), "chieu_cao": ("height", -.15, +.115),  # chiều cao: chênh so với gốc
    "tuoi": ("age", None, .78), "goc_au": ("race", None, "caucasian"), "goc_phi": ("race", None, "african"), "vong_mot": ("cupsize", .2, .82),
}
MACRO_FACE = ["tuoi", "goc_au", "goc_phi"]
