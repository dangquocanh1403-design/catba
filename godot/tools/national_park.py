#!/usr/bin/env python3
"""Mặt đất, đường, đường mòn, hang và cây của Vườn quốc gia Cát Bà (v40, khu trụ sở đo lại ở v49). Chạy: python3 tools/national_park.py
Sau đó chạy lại tools/island_road.py rồi tools/gia_luan_road.py (hai tệp này tỉa cây của vườn ở chỗ nối đường).

Đọc: data/elevation.f32 (Copernicus 30 m; viền mảnh khớp lưới này). Ghi: data/national_park*.

VERIFIED: vị trí đường mòn, đỉnh, tháp, hồ, cổng, quầy vé, nhà theo OSM (bản sửa tới 16/12/2026) và mái nhà, sân, tim đường đo lại
trên ảnh Esri z18 (chỉ để đo, không đưa ảnh vào game). Ở khu cổng, tim đường OSM lệch ảnh 4–5 m nên lấy theo ảnh.
ESTIMATED: mọi cao độ nhỏ hơn 30 m, bề rộng đường mòn, độ dốc bậc đá, lòng hang (OSM chỉ có tim đường trong hang), vị trí từng cây, tảng đá.
Đỉnh Ngự Lâm lấy 225 m theo OSM (cột mốc trên đỉnh ghi 250 m, DEM 30 m chỉ còn 195 m vì làm mượt đỉnh núi đá).
"""
import json
from pathlib import Path
import numpy as np
from scipy import ndimage as nd, sparse as sp
from scipy.interpolate import RectBivariateSpline
from scipy.spatial import cKDTree
import shapely
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from pyproj import Transformer

D = Path(__file__).resolve().parent.parent / 'data'
STEP, SUB = 1.5, 20
C0, C1, R0, R1 = 276, 324, 296, 336     # nút lưới 30 m
SUMMIT = 225.0
LIFT = 0.05                              # mặt lát nổi trên đất

man = json.loads((D / 'manifest.json').read_text())['terrain']
W, N, NX, NZ = man['origin'][0], man['origin'][1], man['width'], man['height']
dem = np.fromfile(D / man['file'], '<f4').reshape(NZ, NX)
X0, Z_TOP = W + (C0 + .5) * 30, N - (R0 + .5) * 30
nx, nz = (C1 - C0) * SUB + 1, (R1 - R0) * SUB + 1
X1, Z_LOW = X0 + (nx - 1) * STEP, Z_TOP - (nz - 1) * STEP
xs, zs = X0 + np.arange(nx) * STEP, Z_TOP - np.arange(nz) * STEP
GX, GZ = np.meshgrid(xs, zs)
PTS = np.c_[GX.ravel(), GZ.ravel()]
rng = np.random.default_rng(1986)        # năm lập vườn

# ---------- OSM: "vĩ,kinh" tính bằng 1e-6 độ từ 20.78 N, 106.98 E ----------
_T = Transformer.from_crs(4326, 32648, always_xy=True)
def g(a, b):
    e, n = _T.transform(106.98 + b / 1e6, 20.78 + a / 1e6)
    return (e - 713212.3122, n - 2293338.518)
def osm(s):
    return [g(*map(int, q.split(','))) for q in s.split()]

TRAIL = {
    'dau': osm("15442,15524 15513,15692"),
    'len1': osm("15513,15692 15756,15663 15888,15585 16108,15546 16254,15551"),
    'len2': osm("16254,15551 16313,15553 16390,15627 16359,15732 16201,15962 16242,16039 16266,16100 16201,16152 16108,16171 16021,16444 15938,16562 15872,16709 15752,16797"),
    'len3': osm("15752,16797 15601,16790 15461,16853 15357,16959 15292,17064 15180,17076 15111,17117 15095,17199 14976,17237 14884,17285 14826,17361 14715,17436 14692,17551 14769,17629"),
    'xuong1': osm("15004,17641 15141,17477 15226,17364 15332,17225 15488,17057 15643,16907 15752,16797"),
    'xuong2': osm("15752,16797 15740,16684 15661,16519 15608,16304 15626,16146 15623,16021 15534,15852 15513,15692"),
    'noi': osm("15004,17641 14951,17648 14869,17633 14805,17625 14769,17629"),
    'kim_giao': osm("14769,17629 14636,17634 14491,17638 14357,17623 14260,17619 14159,17595"),
    'bac_da': osm("14159,17595 13930,17576"),
    'doc': osm("13930,17576 13765,17511 13623,17423 13462,17350 13343,17347 13226,17401 13167,17469 13130,17613 13130,17751 13227,17969 13223,18066 13144,18165 13014,18301 12963,18431 13042,18683"),
    'tat': osm("13042,18683 13175,18608 13293,18538 13340,18493 13404,18433 13466,18343 13509,18265 13592,18188 13746,18088 13835,18025 13924,18011 14001,18009 14111,18041 14258,18023 14406,18001 14485,17984 14560,17957 14713,17907 14838,17849 14902,17778 14960,17708 15004,17641"),
    'thap': osm("13042,18683 12961,18812 12960,18925 13021,19008 13098,19049 13258,19055 13296,19043 13371,18949 13454,18903"),
    'dinh': osm("13454,18903 13625,18854 13844,18874 13971,18955 14022,19039 14116,19169 14186,19287 14243,19306 14367,19308"),
    'ven_ho': osm("16254,15551 16249,15497 16246,15463 16219,15436 16199,15386 16208,15293 16213,15264 16221,15231"),
}
TRACK = {  # đường đất, đủ rộng cho xe máy
    'ao_ech': osm("14942,10456 15451,11173 15766,11539 16562,12341 16652,12567 16848,12694"),
    'ao_ech2': osm("16848,12694 17144,12878 17400,13160"),
    'bac': osm("14809,13583 15434,13368 16194,13010 16440,12956 16634,12912 16742,12836 16848,12694"),
}
CAVE_IN = osm("9465,18000 9339,17995 8811,17916")
CAVE_STEPS = osm("8811,17916 8738,17862 8749,17769 8823,17523 8867,17446 8807,17390 8770,17437")
CAVE = osm("8770,17437 8257,18227 8149,18161 8189,17902 8083,17855 7695,18030 7418,18375 7247,18870 7395,19324")
CAVE_OUT = osm("7395,19324 7309,19565 7176,19535 7165,19590 7142,19618 7067,19879 7108,20050 7299,20299 7431,20481 7637,20895")
PEAK, TOWER, TOWER_FOOT = g(14367, 19308), g(13498, 18845), g(13454, 18903)
KG_ROCK, KG_BOARD, KG_BENCH = g(14706, 17434), g(14657, 17629), g(14686, 17489)

# ---------- đo trên ảnh Esri (tọa độ game x, z) ----------
HIGHWAY = [(-6412, 7654), (-6375, 7605), (-6342, 7560), (-6311, 7520), (-6295, 7500), (-6280, 7480), (-6263.6, 7460), (-6246.5, 7440), (-6229.5, 7420), (-6213.6, 7400), (-6199, 7380), (-6184.5, 7360),
           (-6169.5, 7340), (-6155, 7320), (-6140, 7300), (-6124.7, 7280), (-6109, 7260), (-6100.5, 7250.5), (-6092, 7244.6), (-6080, 7239), (-6060, 7230.6), (-6040, 7222.2), (-6020, 7213), (-6000, 7203), (-5980, 7192.6),
           (-5960, 7181), (-5940, 7169), (-5920, 7157.4), (-5900, 7148), (-5880, 7138.2), (-5860, 7128.2), (-5840, 7118), (-5820, 7108.3), (-5800, 7099.8), (-5780, 7092), (-5760, 7084.6), (-5740, 7078), (-5720, 7072), (-5700, 7066),
           (-5680, 7057), (-5670, 7049), (-5660, 7037), (-5642, 7019), (-5628, 7000), (-5616, 6980), (-5605, 6960), (-5593.5, 6940), (-5581, 6920), (-5568, 6901), (-5558, 6889), (-5540, 6874), (-5520, 6862.6), (-5500, 6853.6), (-5480, 6846),
           (-5460, 6839.6), (-5440, 6833.8), (-5420, 6828.6), (-5400, 6824), (-5380, 6820), (-5360, 6816.2), (-5340, 6812), (-5300, 6804.6), (-5248, 6798), (-5198, 6794.4), (-5170, 6792.4), (-5139, 6790.6), (-5114, 6788.4), (-5098, 6784.6),
           (-5081, 6776), (-5059, 6760), (-5042, 6744), (-5020, 6722), (-4998, 6701), (-4980, 6681), (-4967, 6664), (-4957, 6643), (-4948, 6619), (-4938, 6599), (-4923, 6581)]
SW_ROAD = [(-6372, 7392.5), (-6330, 7393), (-6300, 7393), (-6275, 7392.6), (-6256, 7391.8)]
LINK_N = [(-6275, 7392.8), (-6262, 7395), (-6253, 7400), (-6246.6, 7408), (-6244, 7420), (-6247, 7432), (-6252.5, 7446)]
LINK_S = [(-6275, 7392.6), (-6256, 7391.8), (-6240, 7389.4), (-6225, 7384), (-6210, 7376.6), (-6197, 7368), (-6186, 7357.4), (-6176, 7345.6), (-6169, 7336.4)]
BELL = [(-6104, 7250), (-6097.5, 7255), (-6088, 7250.6), (-6080, 7249.2), (-6070, 7251.2), (-6063, 7254.8), (-6057.4, 7256.8), (-6053.4, 7246.4), (-6056, 7240), (-6051, 7228), (-6080, 7237)]
SERVICE = [(-6059, 7250.4), (-6055, 7252.2), (-6040, 7259.3), (-6022, 7266.8), (-6005, 7273), (-5990, 7277.4), (-5960, 7289), (-5930, 7300.6), (-5900, 7312), (-5880, 7319.6), (-5860, 7327.4), (-5840, 7334.6), (-5812, 7344), (-5770, 7359.4),
           (-5740, 7370.4), (-5707, 7385.2), (-5690, 7391.4), (-5660, 7402.6), (-5622, 7416.4), (-5600, 7424), (-5560, 7437), (-5525, 7449), (-5507, 7455.2), g(15442, 15524)]
LAKE_ROAD = [(-5621, 7416.6), (-5622.4, 7434), (-5624.6, 7462), (-5623.6, 7482), (-5622.6, 7503), (-5620.6, 7528)]
LAKE = [(-5624, 7592), (-5613, 7593.6), (-5596, 7589.2), (-5575, 7584.4), (-5558, 7579.4), (-5546.4, 7571), (-5543, 7560), (-5545, 7550.6), (-5556, 7543.4), (-5575, 7540.4), (-5592, 7540.4), (-5601, 7544), (-5611, 7548.4), (-5619, 7552.6), (-5626, 7558.4), (-5626.4, 7568), (-5625, 7580)]
WEST_WALK = [(-6029.6, 7264.6), (-6032.6, 7275), (-6037, 7287), (-6043, 7303), (-6048, 7319), (-6052.6, 7333)]
EAST_WALK = [(-5996.6, 7279), (-5999.4, 7290), (-6000.4, 7300), (-6003.4, 7315), (-6007.6, 7327.6), (-6011.8, 7340), (-6016, 7349), (-6020.6, 7361), (-6026, 7374), (-6033.6, 7389), g(14942, 10456)]
SOUTH_WALK = [(-5993.6, 7264), (-5992.4, 7252), (-5990.6, 7243), (-5987.4, 7235), (-5984, 7229)]
LOOP_WALK = [(-5994, 7260), (-6003, 7259), (-6015, 7254.6), (-6031, 7248)]
PARKING = [(-6111.7, 7328.5), (-6060.6, 7256.8), (-6070, 7252.6), (-6080, 7250.6), (-6088, 7252), (-6097.2, 7256.6), (-6129, 7296.6), (-6116.7, 7303.3), (-6125.6, 7318.3)]
COURT = [(-6040, 7300), (-6035.8, 7286.4), (-6008.8, 7294.8), (-6004.8, 7307)]
PLAZA = [(-6001, 7271), (-5998.6, 7281), (-5993, 7284), (-5986, 7280), (-5979, 7270), (-5984, 7262), (-5995, 7262)]
YARD = [(-6014, 7232.6), (-5991, 7240.4), (-5984, 7230), (-5976, 7221), (-5972, 7207), (-5984, 7206.4), (-6004, 7217), (-6016, 7224)]
FORE = [(-6136, 7246), (-6128, 7252), (-6112, 7255), (-6104, 7248), (-6094, 7240), (-6086, 7236), (-6098, 7229), (-6112, 7230), (-6124, 7236)]
MUSEUM_STEP = [(-6051.5, 7336.6), (-6019.6, 7345), (-6018.4, 7340.6), (-6050.2, 7332)]
HALL_YARD = [(-6300, 7342), (-6262, 7374), (-6250, 7374), (-6241, 7365), (-6236, 7350), (-6234, 7338), (-6241, 7340.6), (-6269, 7320.6), (-6284, 7317), (-6297, 7322), (-6305, 7330)]
HALL_DRIVE = [(-6308, 7393), (-6307.4, 7362), (-6304, 7345), (-6299, 7325), (-6289, 7309), (-6284.6, 7303)]
# Khu trụ sở Ban quản lý vườn (v49): đo trên ảnh vệ tinh Google 2026 (0,12 m mỗi điểm ảnh, chỉ để đo) khớp vào khung ảnh Esri z18.
# Khung riêng: gốc giữa mặt tiền trụ sở, x sang phải khi đứng ở sân nhìn vào nhà (tây bắc), z ra phía cổng (đông bắc).
HQ_C, HQ_U = (-6219.8, 7303.6), (-.5222, .8528)
def hq(x, z):
    return (HQ_C[0] + HQ_U[0] * x + HQ_U[1] * z, HQ_C[1] + HQ_U[1] * x - HQ_U[0] * z)
HQ_TOP, HQ_LOW = 38.15, 36.15            # sân trên và đường trong cổng: ước theo ảnh chụp từ cổng (nền nhà cao hơn cổng khoảng 3 m)
HQ_GATE = (3.7, 47.5)                    # tâm cổng
HQ_STEPS = (15.4, 33.2)                  # bậc gạch từ mép sân xuống đường
HQ_PLAZA = [hq(*q) for q in [(-26.5, 4.6), (-26.5, 13.6), (-12, 13.4), (-3.2, 12.6), (-3.2, 15.4), (3.8, 15.4), (3.8, 10.4), (27, 10.2), (33, 9), (39, 9.4), (41, 4.5), (33, 3.4), (27.5, 3.4), (26, 1.5), (26, -22), (17.4, -22), (17.4, -2.5), (-15.4, -2.5), (-15.4, 4.6)]]
HQ_RED = [hq(*q) for q in [(-3.2, -1), (-3.2, 15.4), (3.8, 15.4), (3.8, -1)]]
HQ_PATHS = [[hq(*q) for q in r] for r in [[(-2.4, 18.2), (-11.6, 18.0), (-11.8, 26.4), (-2.4, 26.2)], [(2.8, 18.2), (13.4, 18.0), (13.4, 25.6), (2.8, 25.8)]]]
SIDE_LANE = [hq(4.2, 57.5), hq(3.7, 47.5), hq(3.0, 36.5)]
SIDE_LANE2 = [hq(24.5, 33.4), hq(12, 34.8), hq(3.0, 35.6), hq(-10, 35.8), hq(-17, 37.0), hq(-20.0, 40.5)]
HALL_LANE = [(-6237.4, 7346), hq(40, 6.6), hq(27, 6.6)]
SHED_YARD = [hq(*q) for q in [(-22, 34), (-14, 34), (-15.6, 48), (-22, 48)]]
BACK_LANE = [hq(22, -20), (-6252, 7302), (-6255, 7292), (-6256, 7281), (-6251, 7275), (-6236, 7273), (-6222, 7276)]
# Vườn tròn giữa các nhà vườn: lối gạch rộng 2,5 m
RING = [(-6304.5, 7342), (-6309, 7339), (-6314, 7334), (-6320, 7330), (-6328, 7328), (-6333, 7328.8), (-6339, 7332), (-6344, 7338), (-6346.5, 7345), (-6347, 7352), (-6340, 7353), (-6334, 7356), (-6329, 7360.5), (-6325.5, 7364.6), (-6319, 7363.5), (-6313, 7360), (-6310, 7355), (-6307, 7349)]
RING_ARMS = [[(-6347, 7352), (-6353, 7355), (-6358, 7360), (-6361, 7362)], [(-6346.6, 7346), (-6353.6, 7347.2)], [(-6344, 7337), (-6345.2, 7330)], [(-6325.5, 7364.6), (-6323.8, 7367.6)], [(-6318, 7330.4), (-6318, 7313), (-6317.4, 7305.6)], [(-6331.5, 7318), (-6318, 7317.4)], [(-6318, 7313), (-6305, 7318.4)]]
WEST_YARD = [(-6305.5, 7374.6), (-6280, 7375.2), (-6262, 7374), (-6275, 7361), (-6290, 7355), (-6306, 7359)]
WEST_LAWN = [(-6303, 7364.4), (-6303, 7370.4), (-6290.5, 7371), (-6290.5, 7365.6), (-6296, 7363)]
HALL_BED = [(-6285.5, 7324.4), (-6290.5, 7327.6), (-6291.6, 7333), (-6288, 7337.4), (-6284.4, 7336.8), (-6278.4, 7327.4)]
# Cây ở khu trụ sở theo tán trên ảnh vệ tinh: [x, z trong khung trụ sở, cỡ, loại]
HQ_TREES = [(-28.6, 3.2, 1.15, 0), (-19.6, 1.0, 1.15, 0), (-23.5, -5.0, 1.1, 1), (10.4, 14.2, 1.0, 1), (17.6, 14.4, .85, 0), (24.4, 14.6, .95, 1), (30.8, 13.8, 1.05, 0), (33.4, 18.6, 1.0, 1), (-16.4, 17.6, .8, 1), (-22.0, 18.4, .95, 0), 
            (-1.8, 39.8, .5, 1), (-8.6, 39.9, .55, 1), (-8.8, 50.2, 1.15, 0), (-13.4, 45.4, .7, 1), (11.4, 41.2, .95, 1), (16.4, 43.4, .9, 0), (24.8, 39.2, .95, 1), (19.6, 29.0, .75, 0), (-19.0, 31.4, .55, 1), (-23.4, 26.4, 1.0, 0), (30.4, 27.4, .9, 1),
            (30.6, -1.6, .8, 0), (34.6, -4.6, .85, 1), (31.2, -7.8, .85, 1), (35.4, -10.8, .9, 0), (31.4, -14.4, .85, 1), (35.0, -17.6, .9, 0), (31.8, -21.0, .9, 1),
            (-14.6, -20.2, .75, 0), (-9.6, -22.4, .7, 1), (-2.0, -21.6, .6, 0), (4.6, -22.6, .7, 1), (11.4, -21.4, .6, 0)]
WEST_TREES = [(-6319.6, 7348.0, 1.0, 0), (-6333.6, 7351.0, .55, 1), (-6287.6, 7341.6, .95, 1), (-6280.6, 7327.4, .72, 1), (-6297.0, 7353.0, .8, 0), (-6266.6, 7373.6, .8, 1), (-6276.4, 7364.8, .45, 1), (-6271.6, 7369.4, .5, 1), 
              (-6331.4, 7373.8, .85, 0), (-6310.6, 7376.6, .75, 1), (-6356.0, 7355.6, .8, 0), (-6323.6, 7307.4, .85, 1), (-6327.6, 7283.6, .9, 0), (-6286.0, 7293.0, .85, 1), (-6280.6, 7299.4, .9, 0), (-6257.0, 7290.6, .85, 1), (-6272.0, 7276.6, .9, 0), (-6262.0, 7268.0, 1.0, 1), (-6247.0, 7296.0, .8, 0), (-6252.0, 7262.0, .9, 1), (-6241.0, 7279.0, .75, 0), (-6249.0, 7277.6, .7, 1), (-6231.0, 7270.0, .7, 0)]
HQ_SHRUBS = [(s_ * x_ + .3, z_, k_) for s_ in (-1, 1) for x_, z_, k_ in [(4.4, 14.6, 1.0), (4.7, 16.6, 1.2), (4.2, 20.4, 1.1), (4.5, 22.6, 1.35), (4.1, 24.6, 1.0), (4.6, 28.2, 1.3), (4.2, 30.6, 1.1), (4.4, 32.4, .9), (6.4, 15.6, 1.2), (6.8, 27.4, 1.25), (8.8, 12.6 if s_ < 0 else 11.4, 1.0), (11.4, 14.6 if s_ < 0 else 12.0, 1.1), (14.6, 14.8 if s_ < 0 else 11.6, 1.2), (19.0, 14.8 if s_ < 0 else 11.8, 1.1), (22.4, 15.0 if s_ < 0 else 11.6, 1.3)]] + [
             (28.6, 1.4, 1.0), (30.4, 1.6, 1.2), (32.6, 1.0, 1.1), (35.2, 1.2, 1.2), (28.6, -3.4, 1.1), (28.6, -8.6, 1.0), (28.8, -13.4, 1.2), (28.6, -18.0, 1.0)]
OLD_YARD = [(-6313, 7265), (-6291, 7282), (-6281, 7270), (-6284, 7259), (-6299, 7249.5)]
TERRACE = [(-5624.6, 7553), (-5613, 7548), (-5605.6, 7545), (-5606.5, 7538), (-5611, 7527), (-5623, 7527), (-5624, 7538), (-5629.6, 7549), (-5629.6, 7555)]
DECK_N = [(-5628, 7595), (-5614.4, 7594.4), (-5614.6, 7603), (-5627, 7604)]
SHORE_WALK = [(-5628.2, 7552), (-5628.4, 7566), (-5627.4, 7580), (-5626.2, 7596)]
GRASS = [
    [(-6158, 7530), (-6100, 7530), (-6097, 7420), (-6100, 7345), (-6130, 7335), (-6165, 7375), (-6150, 7420)],
    [(-6112, 7335), (-6090, 7345), (-6058, 7378), (-6010, 7376), (-5985, 7350), (-5950, 7336), (-5935, 7306), (-5880, 7326), (-5830, 7345), (-5800, 7345), (-5790, 7325), (-5740, 7352), (-5700, 7330), (-5690, 7290), (-5700, 7190),
     (-5745, 7255), (-5790, 7275), (-5830, 7270), (-5880, 7255), (-5905, 7190), (-5960, 7192), (-5990, 7208), (-6050, 7236), (-6064, 7258)],
    [(-5985, 7075), (-5930, 7090), (-5900, 7125), (-5870, 7130), (-5815, 7105), (-5820, 7080), (-5900, 7085), (-5930, 7055), (-5990, 7035)],
    [(-5935, 7185), (-5900, 7185), (-5850, 7170), (-5790, 7150), (-5780, 7135), (-5830, 7135), (-5900, 7160), (-5930, 7175)],
    [(-6360, 7390), (-6300, 7390), (-6250, 7387), (-6200, 7360), (-6172, 7340), (-6162, 7322), (-6178, 7296), (-6196, 7284), (-6210, 7265), (-6270, 7240), (-6320, 7250), (-6350, 7300)],
    [(-5478, 7432), (-5458, 7432), (-5452, 7395), (-5462, 7368), (-5486, 7365), (-5478, 7400)],
    [(-5657, 7530), (-5634, 7554), (-5600, 7538), (-5588, 7530), (-5600, 7505), (-5615, 7470), (-5655, 7460)],
    [(-5545, 7462), (-5536, 7480), (-5520, 7480), (-5500, 7486), (-5484, 7482), (-5486, 7466), (-5510, 7450), (-5545, 7440)],
    [(-6180, 7260), (-6140, 7262), (-6110, 7236), (-6070, 7230), (-6062, 7208), (-6120, 7195), (-6165, 7195), (-6185, 7215)],
]
SOIL = [[(-6262, 7272), (-6232, 7270), (-6225, 7262), (-6240, 7251), (-6256, 7247), (-6266, 7258)], [(-5925, 7300), (-5905, 7308), (-5862, 7318), (-5858, 7300), (-5880, 7283), (-5915, 7280)], [(-5540, 7447), (-5522, 7452), (-5500, 7470), (-5492, 7484), (-5516, 7478), (-5524, 7462), (-5545, 7455)],
        [(-5654, 7480), (-5630, 7458), (-5628, 7475), (-5640, 7490)], [(-5650, 7506), (-5628, 7502), (-5628, 7516), (-5650, 7515)], [(-5262, 6796), (-5236, 6794), (-5232, 6774), (-5256, 6774)],
        [(-4986, 6580), (-4944, 6596), (-4935, 6560), (-4950, 6538), (-4980, 6540)], [(-5905, 7335), (-5880, 7337), (-5888, 7322), (-5908, 7322)]]
ROCKY = [[(-5282, 6668), (-5262, 6652), (-5236, 6632), (-5210, 6612), (-5168, 6584), (-5160, 6592), (-5205, 6622), (-5240, 6646), (-5274, 6672)], [(-5366, 6722), (-5310, 6722), (-5318, 6702), (-5362, 6704)],
         [(-5215, 6655), (-5170, 6650), (-5120, 6612), (-5128, 6596), (-5190, 6618)]]

# Nhà: [tên, tâm mặt tiền (x, z), hướng ngang (người đứng trước nhìn vào: từ trái sang phải), rộng, sâu]
def front(c, u, w, d):
    u = np.array(u, float); u /= np.linalg.norm(u)
    return [list(map(float, c)), u.tolist(), float(w), float(d)]
def middle(c, u, w, d):  # cho tâm nhà
    u = np.array(u, float); u /= np.linalg.norm(u)
    n = np.array([u[1], -u[0]])     # hướng ra phía người xem
    return front(np.array(c) + n * d / 2, u, w, d)
S0 = (.9497, .3134)
HOUSES = {
    'bao_tang': front((-6035.2, 7341.4), (28.5, 7.6), 29.0, 16.0),
    'nha_chinh': front((-6022.8, 7303.65), S0, 31.6, 14.6),
    'dieu_hanh': front((-6056.2, 7301.0), S0, 18.4, 28.0),
    'nha_sang': middle((-6006.5, 7242.4), (-.94, -.34), 23.0, 9.0),
    've': middle((-6050.0, 7243.6), (-.34, .94), 3.4, 3.2),
    'gac': middle((-6045.4, 7239.0), (-.42, .907), 6.4, 4.4),
    'xe_may': middle((-6072.0, 7281.0), (.574, -.819), 31.0, 4.8),
    'nha_hang': middle((-6126.2, 7306.9), (-.87, -.50), 12.0, 12.0),
    've_sinh': middle((-5980.6, 7234.6), (-.96, -.28), 11.4, 8.0),
    'nha_do_bac': middle((-5989.0, 7411.0), (.92, .40), 17.0, 7.4),
    'chuong_huou': middle((-5929.0, 7277.0), (-.97, -.25), 11.0, 7.0),
    'nha_mai_trang': middle((-5813.0, 7317.6), (-.955, -.30), 20.0, 8.0),
    'choi_vang': middle((-5796.0, 7289.0), (-.97, -.25), 5.6, 5.6),
    'choi_ho1': middle((-5614.0, 7516.0), (0, 1), 8.0, 5.4),
    'choi_ho2': middle((-5615.4, 7503.6), (0, 1), 5.6, 4.6),
    'nha_hang_ho': middle((-5640.0, 7523.4), (-.05, 1), 15.0, 15.0),
    'quan_dau_duong': middle((-5528.4, 7470.6), (.94, .34), 11.0, 11.0),
    'quan_dau_duong2': middle((-5499.4, 7475.1), (.97, .20), 12.0, 7.0),
    'q1': middle((-6124.0, 7264.4), (-.8, .6), 7.0, 6.0), 'q2': middle((-6133.0, 7253.0), (.34, .94), 9.4, 7.0), 'q3': middle((-6177.6, 7220.0), (.9, .4), 7.0, 6.0),
    'q4': middle((-6165.6, 7210.6), (.86, -.5), 11.0, 6.0), 'q5': middle((-6153.0, 7218.4), (.9, -.4), 5.4, 5.0), 'q6': middle((-6147.0, 7201.0), (.87, .5), 14.0, 14.6),
    'q7': middle((-6107.8, 7210.6), (.87, .4), 6.4, 6.4), 'q8': middle((-6098.6, 7216.8), (.8, -.6), 5.6, 5.0), 'q9': middle((-6068.0, 7201.8), (.87, .5), 8.4, 7.0), 'cafe': middle((-6080.0, 7221.6), (.93, -.36), 9.0, 6.0),
    'h1': middle((-6260.2, 7343.6), (-.55, .835), 20.0, 33.0), 'h2': middle((-6292.4, 7378.4), (1, .03), 24.0, 6.6), 'tru_so': front(HQ_C, HQ_U, 32.0, 16.2), 'h4': middle((-6268.6, 7288.4), (.9, .42), 17.0, 14.0),
    'h5': middle((-6328.6, 7300.6), (-.56, .83), 25.0, 15.0), 'h6': middle((-6302.0, 7297.0), (.83, .56), 22.0, 13.0), 'h7': middle((-6345.0, 7374.6), (.98, -.15), 11.0, 9.6), 'h8': middle((-6320.0, 7373.2), (.8, -.6), 12.4, 9.0),
    'h9': middle((-6350.6, 7326.8), (.36, .93), 10.4, 11.0), 'h13': middle((-6361.6, 7368.4), (.99, .05), 10.6, 11.0), 'h14': middle((-6360.4, 7345.2), (-.3, .95), 10.0, 11.6), 'h10': middle(hq(-24.6, 41.0), (-.9, -.42), 13.0, 7.0), 'h11': middle((-6283.0, 7243.0), (.8, .6), 25.0, 20.0), 'h12': middle((-6277.4, 7309.4), (-.83, -.56), 12.0, 5.0),
    'gac_vp': middle(hq(-3.0, 42.0), (-HQ_U[1], HQ_U[0]), 5.0, 3.6), 'choi_vp': middle((-6236.0, 7258.0), (.85, .53), 5.4, 5.4),
    'nha_canh_duong': middle((-6180.6, 7371.4), (.4, -.9), 7.6, 6.4),
    'hang_ve': middle(g(9417, 17947), (0.1, 1), 3.2, 2.6),
    'hang_wc': middle((-5230.5, 6775.5), (.1, 1), 5.0, 4.0),
    'jungle_bar': middle((-4963.2, 6554.4), (-.27, .96), 21.0, 11.4),
}
BUNG_N = 10
bung = [(-5632.4 + 5.2 * k / (BUNG_N - 1), 7559.2 + 34.0 * k / (BUNG_N - 1)) for k in range(BUNG_N)]


# ---------- tiện ích ----------
def resample(line, s):
    L = LineString(line)
    n = max(2, int(np.ceil(L.length / s)) + 1)
    return np.array([L.interpolate(t).coords[0] for t in np.linspace(0, L.length, n)])
def soften(line, sigma, s=1.0):
    """Làm mềm góc gấp, giữ hai đầu."""
    q = resample(line, s)
    if len(q) < 5: return q
    a, b = q[0].copy(), q[-1].copy()
    pad = int(4 * sigma) + 1
    e = np.vstack([2 * a - q[1:pad + 1][::-1] if len(q) > pad else np.repeat(a[None], pad, 0), q, 2 * b - q[-pad - 1:-1][::-1] if len(q) > pad else np.repeat(b[None], pad, 0)])
    e = np.c_[nd.gaussian_filter1d(e[:, 0], sigma), nd.gaussian_filter1d(e[:, 1], sigma)]
    q = e[pad:-pad]
    q[0], q[-1] = a, b
    return q
def rim(shape, gap=.3):
    q = shapely.get_coordinates(shapely.segmentize(shapely.boundary(shape), gap))
    return cKDTree(q)
def dist_to(shape):
    """Khoảng cách từ mọi nút lưới tới hình (0 ở trong), tới viền đã chia nhỏ 0,3 m nên sai dưới 2 cm."""
    out = np.full(len(PTS), 1e3)
    a, b, c, d = shape.bounds
    near = np.flatnonzero((PTS[:, 0] > a - 80) & (PTS[:, 0] < c + 80) & (PTS[:, 1] > b - 80) & (PTS[:, 1] < d + 80))
    r, _ = rim(shape).query(PTS[near], distance_upper_bound=90)
    shapely.prepare(shape)
    r[shapely.contains_xy(shape, PTS[near, 0], PTS[near, 1])] = 0
    out[near] = np.where(np.isfinite(r), r, 1e3)
    return out.reshape(nz, nx)
def interp(f, x, z):
    fi, fj = (np.asarray(x) - X0) / STEP, (Z_TOP - np.asarray(z)) / STEP
    i, j = np.clip(np.floor(fi).astype(int), 0, nx - 2), np.clip(np.floor(fj).astype(int), 0, nz - 2)
    tx, tz = np.clip(fi - i, 0, 1), np.clip(fj - j, 0, 1)
    a, b, c, d = f[j, i], f[j, i + 1], f[j + 1, i], f[j + 1, i + 1]
    return np.where(tx + tz <= 1, a + (b - a) * tx + (c - a) * tz, d + (c - d) * (1 - tx) + (b - d) * (1 - tz))
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
def noise(sigma, seed):
    q = nd.gaussian_filter(np.random.default_rng(seed).standard_normal((nz, nx)), sigma, mode='wrap')
    return q / q.std()

# ---------- mặt đất gốc ----------
ys = N - (np.arange(R0 - 4, R1 + 5) + .5) * 30
xx = W + (np.arange(C0 - 4, C1 + 5) + .5) * 30
spl = RectBivariateSpline(-ys, xx, dem[R0 - 4:R1 + 5, C0 - 4:C1 + 5].astype(float), kx=3, ky=3)
base = spl(-zs, xs)
rough = np.hypot(*np.gradient(base, STEP))
# Núi đá: gờ và hõm nhỏ mà DEM 30 m không có (ESTIMATED).
ridge = 1 - np.abs(noise(9, 1)) * 1.1
base += smooth(.35, 1.0, nd.gaussian_filter(rough, 6)) * (1.5 * ridge + .7 * noise(3.2, 2) + .3 * noise(1.3, 3))
d_peak = np.hypot(GX - PEAK[0], GZ - PEAK[1])
base += (SUMMIT - interp(base, *PEAK)) * np.exp(-(d_peak / 30) ** 2 / 2)
# đỉnh Ngự Lâm là chỗ cao nhất: gờ đá quanh chòi không được cao hơn nền chòi
top_ = SUMMIT - .85 - .10 * np.maximum(0, d_peak - 3.6)
base -= np.maximum(0, base - top_) * .94 * smooth(75, 40, d_peak)
# Mặt nền trơn của thung lũng: chỉ lấy ô thấp, làm mượt mạnh (DEM có lẫn tán cây).
vm = (dem < 46).astype(float)
S30 = nd.gaussian_filter(np.where(dem < 46, dem, 0) * vm, 1.7) / np.maximum(nd.gaussian_filter(vm, 1.7), 1e-3)
S = RectBivariateSpline(-ys, xx, S30[R0 - 4:R1 + 5, C0 - 4:C1 + 5], kx=3, ky=3)(-zs, xs)
T = base.copy()

def rect(h):
    c, u, w, d = h
    u = np.array(u); n = np.array([u[1], -u[0]]); c = np.array(c)
    return Polygon([c - u * w / 2, c + u * w / 2, c + u * w / 2 - n * d, c - u * w / 2 - n * d])
P = lambda r: Polygon(r).buffer(0)
bld = {k: rect(v) for k, v in HOUSES.items()}
hw = soften(HIGHWAY, 5.0)
road_w = 3.9
highway = LineString(hw)
service = soften(SERVICE, 2.5)
lake_road = soften(LAKE_ROAD, 2.0)
links = [soften(SW_ROAD, 3), soften(LINK_N, 2.5), soften(LINK_S, 3)]
zone = unary_union([P(r) for r in (HQ_PLAZA, BELL, PARKING, COURT, PLAZA, YARD, FORE, HALL_YARD, TERRACE, DECK_N, GRASS[4], [(-6112, 7335), (-6050, 7372), (-6010, 7376), (-5985, 7350), (-5975, 7205), (-6050, 7236), (-6070, 7240)])]
                   + [LineString(q).buffer(6) for q in links] + [bld[k].buffer(4) for k in bld if k not in ('hang_ve', 'hang_wc', 'jungle_bar', 'nha_do_bac')] + [P(LAKE).buffer(9), LineString(lake_road).buffer(5)])
dz = dist_to(zone)
room = .30 * np.minimum(dz, 14) + 1.15 * np.maximum(dz - 14, 0)   # sát khu nhà thì thoải, ra ngoài trả lại sườn núi thật
T = S + np.clip(T - S, -room, room)

# ---------- mặt bằng từng khu ----------
easy = lambda d, slope: slope * np.minimum(d, 14) + max(slope, 1.4) * np.maximum(d - 14, 0)    # xa 14 m trở đi trả lại sườn núi thật
def pad(shape, level, slope=.22):
    global T
    m = easy(dist_to(shape), slope)
    T = level + np.clip(T - level, -m, m)
levels = {}
main_pad = unary_union([bld['nha_chinh'], P(COURT)]).buffer(1.5)
c = main_pad.centroid; levels['nha_chinh'] = float(interp(S, c.x, c.y)); pad(main_pad, levels['nha_chinh'])
for k, b in bld.items():
    if k == 'nha_chinh': continue
    if k == 'tru_so': levels[k] = HQ_TOP; pad(unary_union([b.buffer(2.0), P(HQ_PLAZA).buffer(.8)]), HQ_TOP, .16); continue
    ref = T if k in ('hang_ve', 'hang_wc', 'jungle_bar', 'nha_do_bac') else S
    c = b.centroid
    levels[k] = {'h10': 36.75, 'gac_vp': HQ_LOW - .05}.get(k) or float(interp(ref, c.x, c.y)); pad(b.buffer(1.0 if k == 'gac_vp' else 2.0), levels[k], .30)
lake = P(LAKE)
WATER = float(interp(S, -5615, 7530)) - .95       # mặt hồ thấp hơn sân lát phía nam gần 1 m (ảnh)
SHORE = WATER + .75
pad(unary_union([P(TERRACE), LineString(bung).buffer(4.5, cap_style=2), P(DECK_N), LineString(SHORE_WALK).buffer(2)]), SHORE, .22)

# ---------- cao độ dọc đường ----------
def along(line, surf, sigma):
    h = interp(surf, line[:, 0], line[:, 1])
    return nd.gaussian_filter1d(h, sigma, mode='nearest')
def lay(line, h, i):
    """Cao độ đường tại hình chiếu của từng nút lên đoạn gần nhất (i = điểm gần nhất), để mặt dốc không bị bậc 1 m."""
    line, h = np.asarray(line), np.asarray(h); n = len(line); best = h[i].astype(float); far = np.hypot(*(PTS - line[i]).T)
    for a, b in ((np.maximum(i - 1, 0), np.maximum(i, 1)), (np.minimum(i, n - 2), np.minimum(i + 1, n - 1))):
        v = line[b] - line[a]; t = np.clip(((PTS - line[a]) * v).sum(1) / np.maximum((v ** 2).sum(1), 1e-6), 0, 1)
        e = np.hypot(*(PTS - line[a] - v * t[:, None]).T); near = e < far + 1e-9
        best = np.where(near, h[a] + (h[b] - h[a]) * t, best); far = np.where(near, e, far)
    return best
def bench(line, h, half, slope):
    """Ép mặt đất theo đường: bằng phẳng trong `half` m, ra ngoài được dốc tối đa `slope`."""
    global T
    d, i = cKDTree(line).query(PTS, distance_upper_bound=90)
    ok = np.isfinite(d)
    hh = np.where(ok, lay(line, h, np.where(ok, i, 0)), 0)
    m = np.where(ok, easy(np.maximum(0, d - half), slope), 1e3).reshape(nz, nx)
    hh = hh.reshape(nz, nx)
    T = np.where(m < 900, hh + np.clip(T - hh, -m, m), T)
hw_h = along(hw, T, 24)
z_hw = interp(dz, hw[:, 0], hw[:, 1])
bench(hw, hw_h, 6.2, .45)
for q in links:
    bench(q, along(q, T, 6), 4.6, .20)
sv_h = along(service, T, 12); bench(service, sv_h, 3.4, .35)
lr_h = along(lake_road, T, 8); lr_h[-1] = SHORE; bench(lake_road, lr_h, 2.6, .3)
flat_walks = [soften(q, 1.5) for q in (WEST_WALK, EAST_WALK, SOUTH_WALK, LOOP_WALK, HALL_DRIVE, HALL_LANE, SIDE_LANE, SIDE_LANE2)]
road_ = float(interp(T, *hq(4.2, 57.5)))
for n_, q in enumerate(flat_walks):
    h_ = along(q, T, 5)
    if n_ == 6: h_ = np.interp((q - HQ_C) @ (HQ_U[1], -HQ_U[0]), [36.5, 47.5, 57.5], [HQ_LOW, HQ_LOW - .12, road_])     # từ đường lớn qua cổng vào tới chân bậc
    if n_ == 7: h_ = np.interp((q - HQ_C) @ np.array(HQ_U), [-20, -15, -4, 8, 25], [36.75, 36.7, HQ_LOW, HQ_LOW, float(interp(T, *hq(24.5, 33.4)))])
    if n_ == 5: h_ = np.interp((q - HQ_C) @ np.array(HQ_U), [27, 45], [HQ_TOP, float(interp(T, *HALL_LANE[0]))])
    bench(q, h_, 3.4 if n_ == 6 else 2.6 if n_ in (5, 7) else 2.2, .25)
z_ = np.arange(HQ_STEPS[0] + 2.9, HQ_STEPS[1] - 2.8, 1.0)
hq_line = np.array([hq(.3, z) for z in z_])      # nền dốc nằm dưới bậc gạch (bậc dựng trong scripts/park_office.gd)
bench(hq_line, np.interp(z_, HQ_STEPS, [HQ_TOP, HQ_LOW]) - .42, 2.7, .14)
pad(P(HQ_PLAZA).intersection(P([hq(-40, 14.9), hq(50, 14.9), hq(50, -30), hq(-40, -30)])), HQ_TOP, .5)      # mặt sân phẳng tới sát bậc đầu tiên
yard_ = np.clip(1 - dist_to(P(HALL_YARD).difference(bld['h1'].buffer(.6))) / 2.5, 0, 1)     # sân hội trường dốc đều, không gợn theo các nền ghép
T = T + (nd.gaussian_filter(T, 2.6) - T) * yard_
bench(resample(BACK_LANE, 1.0), along(resample(BACK_LANE, 1.0), T, 5), 1.8, .3)
for q in [soften(RING, 1.5)] + [resample(r, 1.0) for r in RING_ARMS]: bench(q, along(q, T, 6), 1.7, .25)

# ---------- mạng đường mòn: cao độ bám đất, dốc không quá mức bậc đá ----------
import osqp
from scipy.ndimage import gaussian_filter1d
def profile(paths, pins, cap, stiff=30.0):
    """paths: {tên: điểm 1 m}; điểm trùng tọa độ ở các đầu là một nút chung. pins: [(điểm, cao)]."""
    key, ids, xy = {}, {}, []
    for k, q in paths.items():
        r = []
        for n, p in enumerate(q):
            kk = (round(p[0], 2), round(p[1], 2)) if n in (0, len(q) - 1) else (k, n)
            if kk not in key: key[kk] = len(xy); xy.append(p)
            r.append(key[kk])
        ids[k] = r
    xy = np.array(xy); n = len(xy)
    aim = interp(T, xy[:, 0], xy[:, 1])
    w = np.ones(n)
    for p, h in pins:
        i = int(np.argmin(np.hypot(*(xy - p).T))); aim[i] = h; w[i] = 3000
    rows, cols, vals, lim = [], [], [], []
    r2, c2, v2, m, e = [], [], [], 0, 0
    for k, r in ids.items():
        c_ = cap[k] if isinstance(cap, dict) else cap
        for a, b in zip(r[:-1], r[1:]):
            L = max(np.hypot(*(xy[a] - xy[b])), .05)
            rows += [e, e]; cols += [a, b]; vals += [-1, 1]; lim.append(c_ * L); e += 1
        for a, b, c__ in zip(r[:-2], r[1:-1], r[2:]):
            r2 += [m] * 3; c2 += [a, b, c__]; v2 += [1, -2, 1]; m += 1
    B = sp.csc_matrix((v2, (r2, c2)), (m, n))
    A = sp.csc_matrix((vals, (rows, cols)), (e, n))
    Q = sp.diags(w) + stiff * B.T @ B
    s = osqp.OSQP(); lim = np.array(lim)
    s.setup(sp.csc_matrix(2 * Q), -2 * w * aim, A, -lim, lim, verbose=False, eps_abs=1e-4, eps_rel=1e-5, max_iter=60000, polishing=True)
    h = s.solve().x
    return {k: np.array([h[i] for i in r]) for k, r in ids.items()}

trail = {k: soften(q, 1.6) for k, q in {**TRAIL, **TRACK}.items()}
cap = {k: .54 for k in trail}; cap.update({k: .30 for k in TRACK}); cap['ven_ho'] = .5
ground_at = lambda p: float(interp(T, *p))
def off_trail(p, clear):   # vật trang trí lùi khỏi lối mòn
    q = np.concatenate([trail[k] for k in trail]); p = np.array(p, float)
    for _ in range(30):
        d = np.hypot(*(q - p).T); i = int(np.argmin(d))
        if d[i] >= clear: break
        p = p + (p - q[i]) / max(d[i], .05) * .15
    return p
KG_ROCK, KG_BOARD, KG_BENCH = off_trail(KG_ROCK, 4.0), off_trail(KG_BOARD, 2.3), off_trail(KG_BENCH, 1.6)
th = profile(trail, [(trail['dau'][0], ground_at(trail['dau'][0])), (trail['ao_ech'][0], ground_at(trail['ao_ech'][0])), (trail['bac'][0], ground_at(trail['bac'][0])), (trail['dinh'][-1], SUMMIT - 1.0), (trail['ven_ho'][-1], SHORE + .2)], cap)
for k in trail:
    bench(trail[k], th[k], 1.75 if k in TRAIL else 2.3, 1.15 if k in TRAIL else .8)
# chỗ các tuyến gặp nhau: mỗi nút theo tuyến gần nó nhất
bd_, bh_ = np.full(len(PTS), 9e3), np.zeros(len(PTS))
for k in TRAIL:
    d, i = cKDTree(trail[k]).query(PTS, distance_upper_bound=3); ok = np.isfinite(d) & (d < bd_)
    bh_ = np.where(ok, lay(trail[k], th[k], np.where(np.isfinite(d), i, 0)), bh_); bd_ = np.where(ok, d, bd_)
m = np.maximum(0, bd_ - 1.4) * 1.15
T = np.where(bd_ < 3, bh_ + np.clip(T.ravel() - bh_, -m, m), T.ravel()).reshape(nz, nx)
tower_y = float(th['thap'][-1])
pad(Point(TOWER).buffer(6.2), tower_y, 1.1)
peak_y = float(th['dinh'][-1])
pad(Point(PEAK).buffer(3.6), peak_y, 1.0)
for k in ('thap', 'dinh'):  # mặt bằng tháp và đỉnh không được phủ lên lối đi
    bench(trail[k], th[k], 1.75, 1.15)

# ---------- hang Trung Trang ----------
cin, cst, cout = soften(CAVE_IN, 1.5), soften(CAVE_STEPS, 1.3), soften(CAVE_OUT, 1.6)
mouth_y, exit_y = 55.5, 60.5   # 112 bậc lên cửa vào; cửa ra lấy theo sườn dốc của đường xuống quán Jungle Bar
cp = {'hang_vao': cin, 'hang_bac': cst}
# lên hết bậc ngay từ chân núi rồi đi ngang vách tới cửa hang (ảnh: lối đi có lan can giả gỗ men vách đá)
st_ = np.r_[0, np.cumsum(np.hypot(*np.diff(cst, axis=0).T))]
climb = np.interp(np.clip(np.arange(0, st_[-1], .25), 0, None), [0, 1.5, 1.5 + (mouth_y - ground_at(cst[0])) / .56, 999], [ground_at(cst[0])] * 2 + [mouth_y] * 2)
climb = np.interp(st_, np.arange(0, st_[-1], .25), gaussian_filter1d(climb, 5, mode='nearest'))
ch = profile(cp, [(cin[0], ground_at(cin[0]))] + [(cst[k], climb[k]) for k in range(1, len(cst))], .60, 60)
down = np.minimum.accumulate(np.r_[exit_y, interp(T, cout[1:, 0], cout[1:, 1])])   # ra khỏi hang là đi xuống, không leo ngược lên sườn
co = profile({'hang_ra': cout}, [(cout[k], down[k]) for k in range(0, 40)] + [(cout[-1], ground_at(cout[-1]))], .48, 60)
for q, h in ((cin, ch['hang_vao']), (cst, ch['hang_bac']), (cout, co['hang_ra'])):
    bench(q, h, 1.9, 1.15)
cv = soften(CAVE, 5.0, 1.0)
cl = np.r_[0, np.cumsum(np.hypot(*np.diff(cv, axis=0).T))]
u_ = cl / cl[-1]
cv_floor = gaussian_filter1d(np.interp(u_, [0, .04, .18, .62, .95, 1], [mouth_y, mouth_y, mouth_y - .8, 49.6, exit_y, exit_y]), 9, mode='nearest') + 1.0 * np.sin(u_ * 21) * smooth(0, .1, u_) * smooth(0, .1, 1 - u_)
wave = np.interp(u_, np.linspace(0, 1, 25), np.random.default_rng(5).random(25))
cv_w = 2.3 + 4.6 * wave ** 1.6                                   # nửa bề rộng lòng hang
cv_h = 3.6 + 6.0 * np.interp(u_, np.linspace(0, 1, 25), np.random.default_rng(8).random(25)) ** 1.3
for a, b in ((.05, 1), (.95, -1)):
    t = smooth(0, .07, u_ if b > 0 else 1 - u_)
    cv_w = 2.7 * (1 - t) + cv_w * t; cv_h = 5.0 * (1 - t) + cv_h * t
din = (cv[4] - cv[0]) / np.linalg.norm(cv[4] - cv[0]); dout = (cv[-5] - cv[-1]) / np.linalg.norm(cv[-5] - cv[-1])
ahead = lambda p, d: (GX - p[0]) * d[0] + (GZ - p[1]) * d[1]
side = lambda p, d: np.abs(-(GX - p[0]) * d[1] + (GZ - p[1]) * d[0])
inside = (ahead(cv[0], din) > .4) | (np.hypot(GX - cv[0][0], GZ - cv[0][1]) > 14)
inside &= (ahead(cv[-1], dout) > .4) | (np.hypot(GX - cv[-1][0], GZ - cv[-1][1]) > 14)
d, i = cKDTree(cv).query(PTS, distance_upper_bound=40)
ok = np.isfinite(d); i = np.where(ok, i, 0)
roof = np.where(ok, cv_floor[i] + cv_h[i] + 2.6 - np.maximum(0, d - cv_w[i] - 1.5) * 1.0, -99).reshape(nz, nx)
T = np.where(inside, np.maximum(T, roof), T)
for q, h in ((cst, ch['hang_bac']), (cout, co['hang_ra'])):   # lối vào, lối ra giữ nguyên
    d, i = cKDTree(q).query(PTS, distance_upper_bound=30)
    ok = np.isfinite(d); hh = np.where(ok, lay(q, h, np.where(ok, i, 0)), 0).reshape(nz, nx)
    m = np.where(ok, np.maximum(0, d - 1.9) * 1.6, 1e3).reshape(nz, nx)
    T = np.where((m < 900) & ~inside | (m == 0) & (np.hypot(GX - q[0][0] if q is cout else GX - q[-1][0], GZ - q[0][1] if q is cout else GZ - q[-1][1]) > 3), np.minimum(np.maximum(T, hh - m), hh + m), T)
holes = []
for p, dd in ((cv[0], din), (cv[-1], dout)):
    for j in range(nz - 1):
        if abs(zs[j] - .75 - p[1]) > 8: continue
        for k in range(nx - 1):
            q = np.array([xs[k] + .75 - p[0], zs[j] - .75 - p[1]])
            if abs(q[0]) < 8 and -.9 < q @ dd < 3.6 and abs(-q[0] * dd[1] + q[1] * dd[0]) < 2.6: holes.append([k, j])

# ---------- hồ ----------
dl = dist_to(lake)
ins = rim(lake).query(PTS)[0].reshape(nz, nx)
near_shore = (dl > 0) & (dl < 14)
T = np.where(near_shore, np.maximum(T, WATER + .32 + 0 * dl), T)
T = np.where(dl == 0, WATER - np.minimum(2.2, .10 + .62 * ins), T)

# ---------- viền mảnh khớp lưới 30 m ----------
coarse = np.maximum(dem, 0)
fi, fj = (GX - W) / 30 - .5, (N - GZ) / 30 - .5
i, j = np.clip(np.floor(fi + 1e-6).astype(int), 0, NX - 2), np.clip(np.floor(fj + 1e-6).astype(int), 0, NZ - 2)
tx, tz = fi - i, fj - j
ha, hb, hc, hd = coarse[j, i], coarse[j, i + 1], coarse[j + 1, i], coarse[j + 1, i + 1]
cg = np.where(tx + tz <= 1, ha + (hb - ha) * tx + (hc - ha) * tz, hd + (hc - hd) * (1 - tx) + (hb - hd) * (1 - tz))
edge = np.minimum(np.minimum(GX - X0, X1 - GX), np.minimum(Z_TOP - GZ, GZ - Z_LOW))
k = smooth(0, 27, edge)
# Đường về thị trấn và đường đi Hiền Hào ra khỏi mảnh: giữ nền đường phẳng tới tận mép để đường xuyên đảo (tools/island_road.py) nối tiếp cùng cao độ.
for q, h_ in ((hw, hw_h), (links[0], along(links[0], T, 6))):
    q, h_ = (q[-70:], h_[-70:]) if q is hw else (q[:60], h_[:60])
    d, i = cKDTree(q).query(PTS, distance_upper_bound=70)
    ok = np.isfinite(d)
    hh = np.where(ok, lay(q, h_, np.where(ok, i, 0)), 0).reshape(nz, nx)
    m = np.where(ok, .5 * np.maximum(0, d - 11.5), 1e3).reshape(nz, nx)
    cg = np.where(m < 900, hh + np.clip(cg - hh, -m, m), cg)
for c_ in (0, nx - 1):   # nút trên mép chỉ gãy ở bội số 7,5 m: trùng nút của cả lưới 1,5 m lẫn lưới 3,75 m bên ngoài nên không hở khe
    cg[:, c_] = np.interp(np.arange(nz), np.arange(0, nz, 5), cg[::5, c_])
T = cg * (1 - k) + T * k

# ---------- mặt lát trải đúng theo tam giác lưới ----------
flat = lambda q, w: LineString(q).buffer(w, cap_style=2, join_style=1)
asphalt = unary_union([flat(hw, road_w), P(BELL)] + [flat(q, 3.7) for q in links]).buffer(.6).buffer(-.6)
frame = box(X0 + .2, Z_LOW + .2, X1 - .2, Z_TOP - .2)
asphalt = asphalt.intersection(frame)
drain = flat(hw, road_w + 1.15).intersection(frame).difference(unary_union([asphalt, P(BELL).buffer(4), P(PARKING).buffer(1.2)] + [flat(q, 6) for q in links]))
houses_u = unary_union([b.buffer(-.05) for b in bld.values()])
tile = P(PARKING).difference(asphalt)
flare = P([hq(-1.2, 58.4), hq(1.2, 53.5), hq(1.0, 47.5), hq(6.6, 47.5), hq(7.0, 53.5), hq(9.6, 58.0), hq(9.6, 62), hq(-1.2, 62)])       # miệng đường loe ra mặt đường lớn
hq_red = P(HQ_RED).difference(bld['tru_so'])
court = P(COURT).difference(bld['nha_chinh'])
slab = unary_union([flat(service, 1.85), P(PLAZA), P(YARD), P(MUSEUM_STEP), flat(lake_road, 1.5), flat(flat_walks[0], 1.25), flat(flat_walks[1], 1.45), flat(flat_walks[2], 1.3), flat(flat_walks[3], 1.25), flat(flat_walks[4], 2.3), 
                    P(WEST_YARD).difference(P(WEST_LAWN)), flat(cin, 1.2), flat(SHORE_WALK, 1.2), flat(SHORE_WALK, 6.5).difference(P(LAKE).buffer(-1.3)).intersection(P([(-5630, 7552), (-5600, 7552), (-5600, 7600), (-5628, 7597)]))]).difference(unary_union([asphalt, tile, court, P(TERRACE)]))
fan = unary_union([P(HQ_PLAZA), P(HALL_YARD), flat(flat_walks[5], 2.6), flat(soften(RING, 1.5), 1.25)] + [flat(r, .8) for r in RING_ARMS] + [flat(r, .55) for r in HQ_PATHS]).difference(unary_union([asphalt, hq_red, P(HALL_BED), houses_u]))
fan = fan.difference(flat(flat_walks[4], 2.3)).buffer(-.05).buffer(.05)
hq_red = unary_union([hq_red, P(HALL_BED).buffer(-1.3).difference(Point(-6280.6, 7327.4).buffer(3.2))]).difference(houses_u)
slab = slab.difference(unary_union([houses_u, fan, hq_red])).buffer(-.05).buffer(.05)
kerb_ = unary_union([fan, hq_red]).buffer(.02).difference(unary_union([flat(r, .8) for r in HQ_PATHS]).buffer(.05)).boundary.difference(unary_union([slab, asphalt, flat(BACK_LANE, 1.3)] + list(bld.values())).buffer(.5)).difference(P([hq(-3.6, 14), hq(4.2, 14), hq(4.2, 17), hq(-3.6, 17)])).difference(unary_union([Point(r[-1]).buffer(1.3) for r in RING_ARMS]))
kerb_ = [np.array(q.simplify(.04).segmentize(2.0).coords) for q in shapely.ops.linemerge(kerb_).geoms if q.length > 1.2]
old = unary_union([P(FORE), P(OLD_YARD), flat(flat_walks[6], 2.9), flat(flat_walks[7], 2.1), flare, P(SHED_YARD), flat(BACK_LANE, 1.3)]).difference(unary_union([asphalt, drain, fan, hq_red, houses_u]))
terrace = P(TERRACE).difference(unary_union([lake]))
jag = lambda q, w, s: unary_union([Point(p).buffer(w * r) for p, r in zip(resample(q, .55), np.random.default_rng(s).uniform(.82, 1.16, 9999))])
dirt = unary_union([jag(trail[k], .85 if k in TRAIL else 1.35, n) for n, k in enumerate(trail)]).simplify(.05)   # lối lên hang và lối ra lát bê tông (park_cave.gd)
dirt = dirt.difference(unary_union([slab, asphalt, terrace, lake.buffer(.3)])).intersection(frame)
marks = []
L = LineString(hw); z_j = [(-6268, 7470), (-6165, 7332)]
s = 0.0
gap_at = lambda p: any(np.hypot(p.x - a, p.y - b) < 13 for a, b in ((-6246, 7440), (-6190, 7366), (-6076, 7240))) 
while s < L.length - 3:
    p = L.interpolate(s)
    if not gap_at(p): marks.append(shapely.ops.substring(L, s, s + 3).buffer(.075, cap_style=2))
    s += 8.0
for o in (-road_w + .28, road_w - .28):
    e = L.offset_curve(o)
    parts = unary_union([Point(-6246, 7440).buffer(17), Point(-6190, 7362).buffer(27), Point(-6078, 7244).buffer(31)])
    marks.append(e.difference(parts).buffer(.06, cap_style=2))
island = P([(-6239, 7414), (-6234, 7415.6), (-6209, 7384.4), (-6212, 7382), (-6226, 7389.6), (-6240, 7395), (-6248, 7397.6), (-6242, 7405)]).difference(asphalt.buffer(.25))
for n_ in range(7):  # vạch xương cá ở mũi đảo giao thông (ảnh vệ tinh)
    a = np.array([-6207.5 + 1.9 * n_, 7383.2 - 2.2 * n_])
    marks.append(LineString([a + (-3.4 + .42 * n_, -1.6 + .2 * n_), a + (.9, .5)]).buffer(.16, cap_style=2))
paint = unary_union(marks).intersection(asphalt.buffer(-.1))

STONES = []
def drape(shape, lift, near=None):
    """Cắt hình theo từng tam giác của lưới đất: mặt lát ôm khít đất ở mọi chỗ. Trả về mảng đỉnh (x, y, z Godot, pháp tuyến nén)."""
    out = []
    shapely.prepare(shape)
    for part in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
        if part.is_empty or part.geom_type != 'Polygon' or part.area < .01: continue
        a, b, c, d = part.bounds
        i0, i1 = max(0, int((a - X0) / STEP)), min(nx - 2, int((c - X0) / STEP))
        j0, j1 = max(0, int((Z_TOP - d) / STEP)), min(nz - 2, int((Z_TOP - b) / STEP))
        I, J = np.meshgrid(np.arange(i0, i1 + 1), np.arange(j0, j1 + 1)); I, J = I.ravel(), J.ravel()
        x, z = X0 + I * STEP, Z_TOP - J * STEP
        tri = np.concatenate([np.stack([np.c_[x, z], np.c_[x + STEP, z], np.c_[x, z - STEP]], 1), np.stack([np.c_[x + STEP, z], np.c_[x + STEP, z - STEP], np.c_[x, z - STEP]], 1)])
        poly = shapely.polygons(tri)
        shapely.prepare(part)
        hit = shapely.intersects(part, poly); tri, poly = tri[hit], poly[hit]
        full = shapely.contains(part, poly)
        out.append(tri[full].reshape(-1, 2))
        cutp = shapely.intersection(part, poly[~full])
        for q in cutp:
            for r in (q.geoms if hasattr(q, 'geoms') else [q]):
                if r.geom_type != 'Polygon' or r.area < 2e-4: continue
                if len(r.interiors):
                    ts = [t for t in shapely.delaunay_triangles(r).geoms if r.contains(t.representative_point())]
                    out += [np.array(t.exterior.coords[:3]) for t in ts]; continue
                e = np.array(shapely.normalize(r).exterior.coords[:-1])
                if abs(r.convex_hull.area - r.area) < 1e-6:
                    out.append(np.array([e[[0, m, m + 1]] for m in range(1, len(e) - 1)]).reshape(-1, 2))
                else:
                    ts = shapely.constrained_delaunay_triangles(r)
                    out += [np.array(t.exterior.coords[:3]) for t in ts.geoms]
    v = np.concatenate(out) if out else np.zeros((0, 2))
    return v, lift

gy, gx = np.gradient(nd.gaussian_filter(T, .7), STEP)
def pack(v, lift):
    h = interp(T, v[:, 0], v[:, 1]) + lift
    a, b = interp(-gx, v[:, 0], v[:, 1]), interp(-gy, v[:, 0], v[:, 1])   # hàng tăng = +z Godot
    l = np.sqrt(a * a + b * b + 1)
    n = np.round((a / l + 1) * 1000) * 4096 + np.round((b / l + 1) * 1000)
    return np.c_[v[:, 0], h, -v[:, 1], n].astype('<f4')
layers = {'asphalt': (asphalt, LIFT), 'drain': (drain, LIFT), 'tile': (tile, LIFT), 'court': (court, LIFT), 'slab': (slab, LIFT), 'fan': (fan, LIFT), 'red': (hq_red, LIFT), 'old': (old, LIFT), 'terrace': (terrace, LIFT), 'paint': (paint, LIFT + .012), 'dirt': (dirt, .035), 'island': (island, .16)}
blob, table, at = [], {}, 0
for k, (shape, lift) in layers.items():
    v = pack(*drape(shape, lift)); blob.append(v); table[k] = [at, len(v)]; at += len(v)
np.concatenate(blob).tofile(D / 'national_park_paving.f32')

# ---------- mặt đi được, mặt vẽ, mặt xa ----------
hard = unary_union([asphalt, drain, tile, court, slab, fan, hq_red, old, terrace])
dh = dist_to(hard)
top = T + np.where(dh == 0, LIFT, 0)
steps_h = np.zeros_like(T)
for q, h in [(trail[k], th[k]) for k in TRAIL] + [(cst, ch['hang_bac']), (cout, co['hang_ra'])]:   # đoạn có bậc: chân đặt giữa mặt bậc
    sl = np.abs(np.gradient(h, np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]))
    d, i = cKDTree(q).query(PTS, distance_upper_bound=1.2)
    ok = np.isfinite(d)
    steps_h.ravel()[ok] = np.maximum(steps_h.ravel()[ok], np.where(sl[i[ok]] > .24, .08, 0))
top = top + steps_h
deep = unary_union([hard]).buffer(-2.2)
ground = np.where(dist_to(deep) == 0, T - .25, T) if not deep.is_empty else T.copy()
ground = np.where(cKDTree(np.concatenate([cst, cout])).query(PTS)[0].reshape(nz, nx) < 1.15, ground - .2, ground)   # dưới bậc bê tông lên hang và lối ra
ground.astype('<f4').tofile(D / 'national_park.f32'); top.astype('<f4').tofile(D / 'national_park_top.f32')
ty, tx_ = np.gradient(top, STEP)
ln = np.sqrt(tx_ ** 2 + ty ** 2 + 1)
np.round(np.stack([-tx_ / ln, -ty / ln], -1) * 127.5 + 127.5).clip(0, 255).astype(np.uint8).tofile(D / 'national_park_n.u8')
B_ = 80
ranges = [[round(float(ground[j:j + B_ + 1, i:i + B_ + 1].min()), 2), round(float(ground[j:j + B_ + 1, i:i + B_ + 1].max()), 2)] for j in range(0, nz - 1, B_) for i in range(0, nx - 1, B_)]
low = T.copy()
mn = nd.minimum_filter(np.where(dh <= 0, T, 1e3), size=13)
low = np.where(mn < 900, np.minimum(T, mn - .35), T)
low = np.where(edge < 1, T, low)
low[::4, ::4].astype('<f4').tofile(D / 'national_park_low.f32')

# ---------- lớp phủ: lá rụng, đất, cỏ, đá ----------
slope = np.hypot(*np.gradient(nd.gaussian_filter(T, 1.2), STEP))
n1, n2 = noise(5, 21), noise(2, 22)
grass_u = unary_union([P(r) for r in GRASS]).difference(unary_union([P(r) for r in SOIL]))
dg = dist_to(grass_u)
verge = (dist_to(flat(hw, 8.5)) == 0) | (dist_to(flat(service, 3.4)) == 0)
grass = np.clip((dg < 1.5) * 1.0 + verge * .9, 0, 1)
soil_u = unary_union([P(r) for r in SOIL] + [flat(q, 1.7) for q in [trail[k] for k in TRACK]])
walk_u = unary_union([flat(trail[k], 1.5) for k in TRAIL] + [flat(q, 1.7) for q in (cst, cout)] + [Point(TOWER).buffer(6), Point(PEAK).buffer(4.6)])
soil = np.maximum((dist_to(soil_u) < 1) * 1.0, (dist_to(walk_u) == 0) * .8)
rock = smooth(.85, 1.55, slope + .22 * n1 + .12 * n2)
rock = np.maximum(rock, (dist_to(unary_union([P(r) for r in ROCKY])) < 1) * smooth(-.6, .8, n1 + slope))
rock = np.maximum(rock, .9 * smooth(20, 9, d_peak) * smooth(.2, 1.0, n2 + slope))
rock *= (soil < .5) & (dz > 3)
cov = np.stack([np.ones_like(T) * .55, soil, grass * (rock < .6) * 1.0, rock * 1.2], -1)
cov[..., 0] *= (1 - grass)
cov = np.stack([nd.gaussian_filter(cov[..., q], .7) for q in range(4)], -1)
cov /= np.maximum(cov.sum(-1, keepdims=True), 1e-3)
np.clip(cov * 255, 0, 255).astype(np.uint8).tofile(D / 'national_park.u8')

# ---------- cây, bụi, đá ----------
water_d = dl
bd = dist_to(unary_union(list(bld.values()) + [Point(p).buffer(3) for p in bung]))
road_d = np.minimum(dist_to(unary_union([asphalt, drain])), dh)
path_line = np.concatenate([trail[k] for k in TRAIL])
track_line = np.concatenate([trail[k] for k in TRACK])
pd_, _ = cKDTree(path_line).query(PTS); pd_ = np.minimum(pd_, cKDTree(np.concatenate([cst, cout])).query(PTS)[0] - .9).reshape(nz, nx)
tk_, _ = cKDTree(track_line).query(PTS); tk_ = tk_.reshape(nz, nx)
tw = np.minimum(np.hypot(GX - TOWER[0], GZ - TOWER[1]) - 6.0, d_peak - 9.5)
mouth_d = np.minimum(np.hypot(GX - cv[0][0], GZ - cv[0][1]), np.hypot(GX - cv[-1][0], GZ - cv[-1][1]))
def at_(f, x, z):
    return f[np.clip(np.round((Z_TOP - z) / STEP).astype(int), 0, nz - 1), np.clip(np.round((x - X0) / STEP).astype(int), 0, nx - 1)]
kg_line = LineString([KG_ROCK, 2 * np.array(KG_BENCH) - np.array(KG_ROCK)])
kg_free = lambda x, z: (np.hypot(x - KG_ROCK[0], z - KG_ROCK[1]) > 4.5) & (shapely.distance(kg_line, shapely.points(x, z)) > 2.8)   # khoảng trống quanh tảng đá Kim Giao
def scatter(gap, jitter=.46):
    a, b = np.meshgrid(np.arange(X0 + 1, X1 - 1, gap), np.arange(Z_LOW + 1, Z_TOP - 1, gap))
    a = a + (np.arange(a.shape[0]) % 2)[:, None] * gap / 2
    a, b = a.ravel() + rng.uniform(-jitter, jitter, a.size) * gap, b.ravel() + rng.uniform(-jitter, jitter, a.size) * gap
    ok = (a > X0 + 1) & (a < X1 - 1) & (b > Z_LOW + 1) & (b < Z_TOP - 1)
    return a[ok], b[ok]
KG = np.array([(KG_ROCK[0] + KG_BOARD[0]) / 2 + 2, KG_ROCK[1] - 6])
kg_d = np.hypot(GX - KG[0], GZ - KG[1]) / 52
rows = []
_x, _z = (GX - HQ_C[0]) * HQ_U[0] + (GZ - HQ_C[1]) * HQ_U[1], (GX - HQ_C[0]) * HQ_U[1] - (GZ - HQ_C[1]) * HQ_U[0]
kept = ((_x > -27) & (_x < 38) & (_z > -23) & (_z < 58)) | (dist_to(P(HALL_YARD)) < 6) | (dist_to(P([(-6355, 7320), (-6358, 7378), (-6300, 7378), (-6300, 7318)])) == 0)   # khu trụ sở: cây đặt tay theo ảnh vệ tinh, không rải ngẫu nhiên
def put(x, z, s, kind, sink=.0):
    n_ = len(x)
    if n_: rows.append(np.c_[x, interp(T, x, z) - sink, -z, s, rng.uniform(0, 6.283, n_), np.full(n_, kind)].astype('<f4'))
def open_(x, z, clear_path):
    return (at_(road_d, x, z) > 1.6) & (at_(bd, x, z) > 2.6) & (at_(water_d, x, z) > 1.2) & (at_(pd_, x, z) > clear_path) & (at_(tk_, x, z) > 2.3) & (at_(tw, x, z) > 0) & (at_(mouth_d, x, z) > 7) & kg_free(x, z)
# rừng khép tán; bãi cỏ và sân: cây lác đác
x, z = scatter(5.3)
ok = open_(x, z, 1.35)
lawn = at_(dg, x, z) < 1
ok &= ~lawn | (rng.random(len(x)) < np.where((x < -5950) & (x > -6130) & (z > 7200), .20, .07))   # vườn quanh nhà: cây che khoảng một phần ba (ảnh vệ tinh)
ok &= ~((at_(road_d, x, z) < 3.4))
ok &= (at_(slope, x, z) < 1.35) | (rng.random(len(x)) < .30)
ok &= at_(kg_d, x, z) > 1
ok &= ~at_(kept, x, z)
ok &= ~((at_(dz, x, z) < 1) & (rng.random(len(x)) < .72))
hill = np.clip((at_(T, x, z) - 45) / 60, 0, 1)
s = rng.uniform(.80, 1.42, len(x)) * (1 - .22 * hill) * np.where(at_(d_peak, x, z) < 26, .62, 1)
kind = (rng.random(len(x)) < .30).astype(float)
put(x[ok], z[ok], s[ok], kind[ok] if False else 0, .3) if False else rows.append(np.c_[x[ok], interp(T, x[ok], z[ok]) - .3, -z[ok], s[ok], rng.uniform(0, 6.283, ok.sum()), kind[ok]].astype('<f4'))
# rừng Kim Giao: thân thẳng, tán gọn, mọc dày
x, z = scatter(3.9)
ok = open_(x, z, 1.2) & (at_(kg_d, x, z) <= 1) & (at_(slope, x, z) < 1.5) & kg_free(x, z) & (np.hypot(x - KG_BOARD[0], z - KG_BOARD[1]) > 2)
put(x[ok], z[ok], rng.uniform(.78, 1.18, ok.sum()), 2, .2)
# vành rừng quanh mảnh đất chi tiết (420 m), trên đất DEM 30 m: để nhìn từ đỉnh Ngự Lâm và từ cổng ra không thấy núi trọc.
# Ảnh vệ tinh Esri quanh vườn: rừng kín cả sườn lẫn đáy thung lũng.
EDGE = 420
a, b = np.meshgrid(np.arange(X0 - EDGE, X1 + EDGE, 9.2), np.arange(Z_LOW - EDGE, Z_TOP + EDGE, 9.2))
x, z = a.ravel() + rng.uniform(-3.4, 3.4, a.size), b.ravel() + rng.uniform(-3.4, 3.4, a.size)
ok = (x < X0 - 2) | (x > X1 + 2) | (z < Z_LOW - 2) | (z > Z_TOP + 2)
x, z = x[ok], z[ok]
u, v = (x - W) / 30 - .5, (N - z) / 30 - .5; c, r = u.astype(int), v.astype(int); u, v = u - c, v - r
h_ = np.stack([dem[r, c], dem[r, c + 1], dem[r + 1, c], dem[r + 1, c + 1]])
y = (h_[0] * (1 - u) + h_[1] * u) * (1 - v) + (h_[2] * (1 - u) + h_[3] * u) * v
ok = (y > 3) & (rng.random(len(x)) < .95)
print('vành rừng', ok.sum(), 'trên', len(ok))
rows.append(np.c_[x[ok], y[ok] - .7, -z[ok], rng.uniform(.85, 1.45, ok.sum()), rng.uniform(0, 6.283, ok.sum()), (rng.random(ok.sum()) < .30).astype(float)].astype('<f4'))
# cây bụi dưới tán, dọc lối đi và quanh khu nhà
x, z = scatter(2.1)
near = np.minimum(at_(pd_, x, z), np.minimum(at_(road_d, x, z), at_(tk_, x, z)))
ok = open_(x, z, 1.05) & (at_(slope, x, z) < 1.4) & (near < 15) & (rng.random(len(x)) < np.where(near < 6, .42, .26)) & (at_(dg, x, z) > 1)
ok &= ~at_(kept, x, z)
kind = np.where(rng.random(len(x)) < .26, 4., 3.)   # 4: ráy lá to
rows.append(np.c_[x[ok], interp(T, x[ok], z[ok]) - .06, -z[ok], rng.uniform(.7, 1.5, ok.sum()), rng.uniform(0, 6.283, ok.sum()), kind[ok]].astype('<f4'))
# cỏ và lá thấp sát lối đi
x, z = scatter(1.05)
near = np.minimum(at_(pd_, x, z), np.minimum(at_(road_d, x, z) + .3, at_(tk_, x, z) - .9))
ok = open_(x, z, .95) & (near < 4.2) & (rng.random(len(x)) < .34) & (at_(slope, x, z) < 1.5)
put(x[ok], z[ok], rng.uniform(.7, 1.35, ok.sum()), 7, .03)
# cỏ trên bãi và vệ đường
x, z = scatter(.95)
ok = (at_(road_d, x, z) > .25) & (at_(bd, x, z) > .2) & (at_(water_d, x, z) > .5) & (at_(tk_, x, z) > 1.7) & (at_(pd_, x, z) > 1.2) & (at_(cov[..., 2], x, z) > .5) & ((at_(dg, x, z) < 1) | (at_(road_d, x, z) < 4))
put(x[ok], z[ok], rng.uniform(.65, 1.3, ok.sum()), 8, .02)
# tảng đá vôi: hai bên lối mòn, trên sườn dốc, quanh đỉnh
x, z = scatter(2.6)
pdn = at_(pd_, x, z)
ok = open_(x, z, 1.15) & (rng.random(len(x)) < np.where(pdn < 5, .30, .0) + np.where(at_(rock, x, z) > .5, .13, .0) + np.where(at_(d_peak, x, z) < 19, .5, 0)) & (at_(dz, x, z) > 6)
r_ = rng.uniform(.5, 1.0, len(x)) ** 1.5
put(x[ok], z[ok], np.where(pdn < 2.2, .45, 1.25)[ok] * (.45 + 1.4 * r_[ok]), 5, .12)
x, z = scatter(12.5)
ok = open_(x, z, 3.4) & (at_(slope, x, z) > .8) & (rng.random(len(x)) < .55) & (at_(dz, x, z) > 15)
put(x[ok], z[ok], rng.uniform(1.6, 3.6, ok.sum()), 6, .7)
hand = [(*hq(a, b), k_, t_, .3) for a, b, k_, t_ in HQ_TREES] + [(a, b, k_, t_, .3) for a, b, k_, t_ in WEST_TREES] + [(*hq(a, b), k_, 3, .06) for a, b, k_ in HQ_SHRUBS]
hand = [q for q in hand if q[3] == 3 or at_(bd, np.array([q[0]]), np.array([q[1]]))[0] > 1.0]
hx, hz, hk, ht, hs_ = np.array(hand).T
rows.append(np.c_[hx, interp(T, hx, hz) - hs_, -hz, hk, np.random.default_rng(48).uniform(0, 6.283, len(hx)), ht].astype('<f4'))
plants = np.concatenate(rows); plants.tofile(D / 'national_park_plants.f32')

# ---------- ghi ----------
r2 = lambda a: [[round(float(v), 2) for v in q] for q in a]
line3 = lambda q, h: r2(np.c_[q, h])
def borders(shape):
    """Đường viền để đặt bó vỉa: [[x, z, cao], ...]."""
    out = []
    for p in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
        for q in [p.exterior] + list(p.interiors):
            v = np.array(LineString(q.coords).simplify(.04).segmentize(2.0).coords); out.append(line3(v, interp(top, v[:, 0], v[:, 1])))
    return out
hs = {k: {'c': r2([v[0]])[0], 'u': [round(q, 5) for q in v[1]], 'w': v[2], 'd': v[3], 'y': round(float(levels[k]), 3)} for k, v in HOUSES.items()}
isle = nd.label(nd.binary_opening(dem[::3, ::3] > 1.5, iterations=2))[0]     # hình đảo cho bảng bản đồ
isle = isle == 1 + int(np.argmax(np.bincount(isle.ravel())[1:]))
jj, ii = np.nonzero(isle)
isle = unary_union([box(i, -j - 1, i + 1, -j) for j, i in zip(jj, ii)]).buffer(2).buffer(-2).simplify(2.2)
isle = max(isle.geoms, key=lambda q: q.area) if hasattr(isle, 'geoms') else isle
a_, b_, c_, d_ = isle.bounds
isle_xy = [[round((x - (a_ + c_) / 2) / (c_ - a_), 4), round((y - (b_ + d_) / 2) / (c_ - a_), 4)] for x, y in np.array(isle.exterior.coords)[:-1]]
isle_at = lambda x, z: [round((((x - W) / 90) - (a_ + c_) / 2) / (c_ - a_), 4), round((-(N - z) / 90 - (b_ + d_) / 2) / (c_ - a_), 4)]
inner = np.array(service)[int(np.argmin(np.hypot(service[:, 0] + 5812, service[:, 1] - 7344)))]
json.dump({
    'x0': X0, 'zTop': Z_TOP, 'step': STEP, 'nx': nx, 'nz': nz, 'c0': C0, 'r0': R0, 'cols': C1 - C0, 'rows': R1 - R0, 'low': 4, 'ranges': ranges,
    'paving': table, 'holes': holes, 'houses': hs, 'bungalows': [[round(a, 2), round(b, 2)] for a, b in bung], 'shore': round(SHORE, 3), 'water': round(WATER, 3), 'lake': r2(LAKE),
    'highway': line3(hw[::2], interp(top, hw[::2, 0], hw[::2, 1])), 'service': line3(service, interp(top, service[:, 0], service[:, 1])), 'lake_road': line3(lake_road, interp(top, lake_road[:, 0], lake_road[:, 1])),
    'trails': {k: line3(trail[k], th[k]) for k in trail}, 'cave_walk': {'vao': line3(cin, ch['hang_vao']), 'bac': line3(cst, ch['hang_bac']), 'ra': line3(cout, co['hang_ra'])},
    'cave': [[round(float(q), 3) for q in v] for v in np.c_[cv, cv_floor, cv_w, cv_h]], 'kerbs': {'tile': borders(tile), 'court': borders(court), 'island': borders(island)},
    'peak': [*r2([PEAK])[0], round(peak_y, 3)], 'tower': [*r2([TOWER])[0], round(tower_y, 3)], 'tower_foot': r2([TOWER_FOOT])[0], 'kg_rock': r2([KG_ROCK])[0], 'kg_board': r2([KG_BOARD])[0], 'kg_bench': r2([KG_BENCH])[0],
    'walks': [line3(q, interp(top, q[:, 0], q[:, 1])) for q in flat_walks], 'inner_gate': r2([inner])[0], 'deck': r2(DECK_N), 'fountain': r2([(-6016.4, 7283.6)])[0],
    'botanic': r2([g(14774, 13273)])[0], 'cave_boards': r2([g(9453, 17994), g(9296, 17949)]),
    'isle': isle_xy, 'isle_here': isle_at(-6055, 7252), 'isle_town': isle_at(0, 0), 'isle_ferry': isle_at(-13900, 9800),
    'hq': {'top': HQ_TOP, 'low': HQ_LOW, 'gate': HQ_GATE, 'steps': HQ_STEPS, 'plaza': r2(HQ_PLAZA), 'ring': r2(soften(RING, 1.5)), 'kerbs': [line3(v, interp(top, v[:, 0], v[:, 1])) for v in kerb_], 'bed': r2(HALL_BED)},
    'place': {'id': 'vuon-quoc-gia', 'name': 'Vườn quốc gia Cát Bà', 'game': [-6069.0, 7246.0], 'look': [-6040.0, 7259.0]},
    'hq_place': {'id': 'tru-so-vuon-quoc-gia', 'name': 'Trụ sở Vườn quốc gia Cát Bà', 'game': [round(v, 2) for v in hq(0.0, 13.4)], 'look': [round(v, 2) for v in hq(0.0, 0.0)]},
}, open(D / 'national_park.json', 'w'), separators=(',', ':'))

# ---------- kiểm tra ----------
def grade(q, h):
    return np.abs(np.diff(h)) / np.maximum(np.hypot(*np.diff(q, axis=0).T), .05)
print('lưới %dx%d, x %.1f..%.1f, z %.1f..%.1f, cao %.1f..%.1f' % (nx, nz, X0, X1, Z_LOW, Z_TOP, T.min(), T.max()))
print('mặt lát', {k: v[1] // 3 for k, v in table.items()}, 'cây', {int(k): int((plants[:, 5] == k).sum()) for k in np.unique(plants[:, 5])}, 'lỗ hang', len(holes))
print('dốc nhất: đường lớn %.3f, đường bê tông %.3f, đường hồ %.3f' % (grade(hw, hw_h).max(), grade(service, sv_h).max(), grade(lake_road, lr_h).max()), {k: round(float(grade(trail[k], th[k]).max()), 2) for k in trail}, 'hang', [round(float(grade(q, h).max()), 2) for q, h in ((cin, ch['hang_vao']), (cst, ch['hang_bac']), (cout, co['hang_ra']))])
print('nước hồ %.2f, bờ %.2f, tháp %.1f, đỉnh %.1f' % (WATER, SHORE, tower_y, peak_y), 'nền nhà', {k: round(v, 1) for k, v in levels.items()})
off = {k: float(np.abs(interp(T, trail[k][:, 0], trail[k][:, 1]) - th[k]).max()) for k in trail}
print('lệch đất so với tim đường mòn', {k: round(v, 2) for k, v in off.items()})
cover = interp(T, cv[4:-4, 0], cv[4:-4, 1]) - (cv_floor + cv_h)[4:-4]
print('đất trên trần hang: ít nhất %.1f m; dài hang %.0f m' % (cover.min(), cl[-1]))
