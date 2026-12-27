import json,math,numpy as np
from pyproj import Transformer
O=(713212.3122,2293338.518)
T=Transformer.from_crs(32648,4326,always_xy=True); B=Transformer.from_crs(4326,32648,always_xy=True)
def lonlat(x,z): return T.transform(np.asarray(x)+O[0],np.asarray(z)+O[1])
def game(lon,lat):
    a,b=B.transform(lon,lat); return np.asarray(a)-O[0],np.asarray(b)-O[1]
