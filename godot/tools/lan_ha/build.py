"""Bước 2: nặn vịnh Lan Hạ trên lưới 3,75 m, ghi data/lan_ha.bin. Chạy: python3 tools/lan_ha/build.py (từ thư mục dự án).
Vào: land.png, sand.png, rock.png, dem20.npy (extract.py), data/elevation.f32. Đường bờ theo ảnh Esri + OSM; dáng núi lớn theo
Copernicus GLO-30; vách dựng, khe đá, đáy biển là ESTIMATED (DEM 30 m không đo được vách)."""
import math,os,sys,json,struct,zlib,time,numpy as np,cv2
from scipy import ndimage as nd
HERE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,HERE)
ROOT=os.path.dirname(os.path.dirname(HERE));T0=time.time()
def log(*a): print('%5.1f'%(time.time()-T0),*a,flush=True)
SEA=-0.25
S=3.75;CELL=64;CH=240.0
GX0=-14647.3122+240*55;GZ1=16586.482-240*31 # góc tây bắc lưới, trùng đỉnh DEM 30 m
NCX,NCZ=54,55
NX,NZ=NCX*CELL+1,NCZ*CELL+1
MX0,MZ1=-1500.,9300. # góc mặt nạ 2 m
from places import *
gx=GX0+np.arange(NX)*S;gz=GZ1-np.arange(NZ)*S
def samp(a,x,z,x0,z1,res,order=cv2.INTER_LINEAR,bv=0):
  """Lấy mẫu ảnh a (ô res, tâm ô lệch nửa ô) tại lưới x, z."""
  mx=np.repeat((((x-x0)/res)-.5).astype(np.float32)[None],len(z),0);mz=np.repeat((((z1-z)/res)-.5).astype(np.float32)[:,None],len(x),1)
  return cv2.remap(a,mx,mz,order,borderMode=cv2.BORDER_CONSTANT,borderValue=bv)
rng=np.random.default_rng(44)
def vnoise(scale,seed,octaves=3,shape=(NZ,NX),step=S):
  """Nhiễu trơn -1..1, bước sóng scale (m)."""
  out=np.zeros(shape,np.float32);amp=1.;tot=0
  r=np.random.default_rng(seed)
  for o in range(octaves):
    f=scale/step/2**o
    if f<1.2: break
    n=(int(shape[0]/f)+4,int(shape[1]/f)+4)
    g=r.uniform(-1,1,n).astype(np.float32)
    M=np.float32([[1/f,0,1],[0,1/f,1]])
    out+=amp*cv2.warpAffine(g,M,(shape[1],shape[0]),flags=cv2.INTER_CUBIC|cv2.WARP_INVERSE_MAP,borderMode=cv2.BORDER_REFLECT);tot+=amp*.55;amp*=.5
  return out/tot
def ridge(scale,seed,octaves=2): return 1-2*np.abs(vnoise(scale,seed,octaves))
land=cv2.imread(HERE+'/land.png',0)>127;sand=cv2.imread(HERE+'/sand.png',0)>127;rock=cv2.imread(HERE+'/rock.png',0).astype(np.float32)/255
for x0,x1,z0,z1,r in CLOSE: # vá bờ trong bóng núi
  b=np.s_[int((MZ1-z1)/2):int((MZ1-z0)/2),int((x0-MX0)/2):int((x1-MX0)/2)]
  land[b]|=nd.binary_closing(np.pad(land[b],20,mode='edge'),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(r+1,r+1)))[20:-20,20:-20]
for q in ERASE:
  m=np.zeros(land.shape,np.uint8);cv2.fillPoly(m,[np.round([[(x-MX0)/2,(MZ1-z)/2] for x,z in q]).astype(int)],1);land&=m==0
# mép bãi: dải tối sát nước trước bãi cát là nước nông, không phải đất; còn 3 m ngoài cùng là cát ướt
sand&=land;di=cv2.distanceTransform(land.astype(np.uint8),cv2.DIST_L2,5)*2
_d,(_a,_b)=nd.distance_transform_edt(~sand,return_indices=True);_d=_d*2;front=land&~sand&(_d<18)&(di<di[_a,_b]+1)
land&=~(front&(_d>3));sand|=front&(_d<=3)
_l,_n=nd.label(land);_c=np.bincount(_l.ravel());land&=_c[_l]>=20
# --- khoảng cách có dấu tới bờ (m), làm tròn răng cưa 2 m
d_in=cv2.distanceTransform(land.astype(np.uint8),cv2.DIST_L2,5)*2;d_out=cv2.distanceTransform((~land).astype(np.uint8),cv2.DIST_L2,5)*2
sd2=np.where(land,d_in-1,1-d_out).astype(np.float32);sd2=cv2.GaussianBlur(sd2,(0,0),1.6)
sd=samp(sd2,gx,gz,MX0,MZ1,2,bv=-200.)
# bờ đá lồi lõm vài mét (dưới độ phân giải ảnh), không áp ở bãi cát
ds2=cv2.distanceTransform((~sand).astype(np.uint8),cv2.DIST_L2,5)*2
ds=samp(ds2.astype(np.float32),gx,gz,MX0,MZ1,2,bv=999.)
sandy=np.clip(1-ds/22,0,1)
sd+=(1-np.clip(1-(ds-10)/40,0,1))*(vnoise(26,1,2)*2.2+vnoise(11,2,1)*.9)*np.clip(1-np.abs(sd)/40,0,1)
log('bờ')
# --- DEM: elevation.f32 ở vùng cũ, dem20 bên ngoài
E=np.fromfile(ROOT+'/data/elevation.f32',np.float32).reshape(611,703);el=np.where(E<=-9998,np.nan,np.maximum(E,0))
elz=np.nan_to_num(el,nan=0.).astype(np.float32)
D20=np.load(HERE+'/dem20.npy').astype(np.float32)/10
dem=samp(np.maximum(D20,0),gx,gz,-2000.,8500.,20,cv2.INTER_CUBIC)
old=samp(elz,gx,gz,-14662.3122,16601.482,30,cv2.INTER_CUBIC)
north=np.clip((gz-8300)/150,0,1)[:,None] # dem20 hết ở 8.500
dem=np.where(np.isfinite(dem),dem,0);dem=np.maximum(dem*(1-north)+old*north,0)
# lưới 30 m đang có của game (đỉnh biển = đáy thoải), dùng làm mép chung
seacell=np.isnan(el);dc=cv2.distanceTransform(seacell.astype(np.uint8),cv2.DIST_L1,3)
coarse=np.where(seacell,np.where(dc<=16,-np.minimum(.35+dc*30*.06,12),-12),elz).astype(np.float32)
def coarse_at(x,z):
  fi=np.clip((x+14662.3122)/30-.5,0,701.999);fj=np.clip((16601.482-z)/30-.5,0,609.999);i=fi.astype(int);j=fj.astype(int);u=fi-i;v=fj-j
  a,b,c,d=coarse[j,i],coarse[j,i+1],coarse[j+1,i],coarse[j+1,i+1]
  h=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
  return np.where((x>6427)|(z<-1728),-12.,h)
# --- ô 30 m thuộc vịnh
NI,NJ=NCX*8,NCZ*8
cx=GX0+(np.arange(NI)+.5)*30;cz=GZ1-(np.arange(NJ)+.5)*30
lab,n=nd.label(land);
sea=~land;slab,_=nd.label(sea);big=np.bincount(slab.ravel());big[0]=0;opensea=slab==big.argmax()
def at2(a,x,z): return a[np.clip(((MZ1-z)/2).astype(int),0,a.shape[0]-1),np.clip(((x-MX0)/2).astype(int),0,a.shape[1]-1)]
main=np.isin(lab,[lab[int((MZ1-z)/2),int((x-MX0)/2)] for x,z in ((0,8000),(300,0),(700,2600))]) # đảo Cát Bà (hai phần nối nhau ngoài khung)
XX,ZZ=np.meshgrid(cx,cz)
dsea=cv2.distanceTransform((~opensea).astype(np.uint8),cv2.DIST_L2,5)*2
own=~(nd.binary_dilation(at2(main,XX,ZZ),iterations=1)&(at2(dsea,XX,ZZ)>210))
own&=~((XX>-907.4-60)&(XX<1192.7)&(ZZ>-1503.6)&(ZZ<1046.5)) # mảnh 5 m của thị trấn
own&=~((XX<1192.7)&(ZZ<1300)&(ZZ>-1600)&at2(nd.binary_dilation(main,iterations=60),XX,ZZ)&(XX>-1500))
own&=~((XX<600)&(ZZ<3500)&(ZZ>-1500))&~(at2(nd.binary_dilation(main,iterations=8),XX,ZZ)&(ZZ<-1500))&~((XX<1192.7)&(ZZ<1300)&(ZZ>-1600))
# khung bến Bèo (v43): chỉ giữ đảo lớn trước bến và các đảo đã thống nhất
F=(XX>600)&(XX<1700)&(ZZ>-300)&(ZZ<1300)
ids=set(np.unique(lab[int((MZ1-300)/2),int((1500-MX0)/2):int((2100-MX0)/2)]))-{0};log('đảo lớn trước bến',ids)
fr=(slice(int((MZ1-1420)/2),int((MZ1+420)/2)),slice(int((480-MX0)/2),int((1820-MX0)/2)))
mine2=np.isin(lab,list(ids))&land;mine2[:,:int((1440-MX0)/2)]=False
yy,xx=np.mgrid[0:land.shape[0],0:land.shape[1]].astype(np.float32);
def box(x0,x1,z0,z1): return (slice(int((MZ1-z1)/2),int((MZ1-z0)/2)),slice(int((x0-MX0)/2),int((x1-MX0)/2)))
for b in [(1596,1700,960,1300),(1500,1700,-350,-230),(1440,1700,-100,700),(1590,1700,690,830)]:
  s=box(*b);mine2[s]|=land[s]
theirs=land&~mine2
dm=cv2.distanceTransform((~mine2).astype(np.uint8),cv2.DIST_L2,5)*2;dt=cv2.distanceTransform((~theirs).astype(np.uint8),cv2.DIST_L2,5)*2
own&=~F|((at2(dm,XX,ZZ)<at2(dt,XX,ZZ))&(at2(dm,XX,ZZ)<75))
own=nd.binary_opening(own,np.ones((2,2)))
_l,_n=nd.label(~own);_c=np.bincount(_l.ravel());own|=(_c[_l]<90)
for x0,x1,z0,z1,v in BLEND: own[(XX>x0)&(XX<x1)&(ZZ>z0)&(ZZ<z1)]=v
log('ô thuộc vịnh',own.sum(),'/',own.size)
# khoảng cách từ đỉnh 4 m tới ô không thuộc vịnh (mép ngoài khung lưới là biển, không cần)
o1=cv2.resize(own.astype(np.uint8),(NI*15,NJ*15),interpolation=cv2.INTER_NEAREST) # 2 m
de=cv2.distanceTransform(np.pad(o1,1,constant_values=1),cv2.DIST_L2,5)*2
edge=cv2.remap(de,np.repeat(((gx-GX0)/2+.5).astype(np.float32)[None],NZ,0),np.repeat(((GZ1-gz)/2+.5).astype(np.float32)[:,None],NX,1),cv2.INTER_LINEAR,borderValue=999)
# --- dáng núi
R=int(56/S);ker=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*R+1,2*R+1))
half=cv2.dilate(np.maximum(sd,0),ker) # nửa bề ngang chỗ này
K=cv2.GaussianBlur(cv2.dilate(dem,ker),(0,0),7);K=np.maximum(K,np.minimum(5+half*.85,36))
n1=vnoise(150,3,2);n2=vnoise(60,4,3);n3=ridge(44,5,2);n4=ridge(19,6,1);n5=vnoise(9,7,1)
L=np.clip(9+8*n1+6*n2,3.2,30) # nhỏ = vách dựng, lớn = sườn thoải
sp=np.maximum(sd,0)
cliff=K*(.74+.20*n2+.10*vnoise(34,10,2))*(1-np.exp(-sp/L))
inland=np.clip((sp-25)/70,0,1)
body=dem*(1.12+.10*n1*inland)
h=np.maximum(body*np.clip(sp/12,0,1)**.7,cliff*(1-.55*inland)+body*.0)
amp=np.clip(h/28,0,1)*np.clip(sp/10,0,1)
h=h+amp*(n3*2.6+n4*1.7+n5*1.1+n2*5.0+vnoise(22,9,2)*2.4)
# vách nhiều tầng: từng bậc 9-16 m dốc đứng xen thềm có cây
bz=12+3*n1;ph=h/bz+.8*n2+.5*vnoise(90,11,1);fr_=ph-np.floor(ph);st=np.clip((fr_-.30)/.40,0,1);st=st*st*(3-2*st)
h+=(st-fr_)*bz*.80*np.clip(h/14,0,1)*np.clip(sp/14,0,1)*np.clip(.35+.9*vnoise(210,12,2)+.4,0,1)
# khe nứt dựng đứng trên vách: rãnh sâu theo nhiễu hẹp
h-=np.clip(h/25,0,1)*np.clip(1-sp/45,0,1)*4.5*np.clip(ridge(30,8,1)-.72,0,1)/.28*np.clip(sp/5,0,1)
h=np.maximum(h,.55*sp) if False else np.maximum(h,np.minimum(sp*1.5,2.6))
# gần mép nước: dốc đều để đường bờ mượt
slope=np.clip(1.75+.6*n2,1.1,2.6)
near=np.clip(sp/5,0,1);h=h*near+(sp*slope)*(1-near)
# bãi cát
beach=np.clip(sd*.075,0,2.1)+np.maximum(sd-26,0)*.03
k=np.clip(ds/20,0,1);k=k*k*(3-2*k)
h=np.where(sd>0,np.minimum(h*k+beach*(1-k),beach+ds*1.15+np.maximum(ds-14,0)*1.5),h)
# --- đáy biển
o=np.maximum(-sd,0)
deep=np.where(o<4,o*1.5,6+(o-4)*.16);w=np.clip(1-(ds-6)/65,0,1);w=w*w*(3-2*w)
gentle=o*.045+np.maximum(o-45,0)*.10
floor=-(deep*(1-w)+gentle*w);floor=np.maximum(floor*(1+.06*n2),-12)
h=np.where(sd>0,h,floor)+SEA
lagoon=at2(opensea,*np.meshgrid(gx,gz))
# --- mặt bằng, bến, đường mòn: ghi đè theo places.py
road=np.zeros((NZ,NX),np.float32)
def patch(pts,lv,line=0.,keep=2.,bank=1.3,mark=1.,soft=1.5):
  """Đặt mặt đất trong đa giác (hoặc quanh đường gấp khúc rộng `line`) về cao độ lv (số hoặc một số mỗi điểm)."""
  p=np.array([[(x-GX0)/S,(GZ1-z)/S] for x,z in pts]);bx0,by0=np.maximum(np.floor(p.min(0)).astype(int)-14,0);bx1,by1=np.ceil(p.max(0)).astype(int)+14
  s=np.s_[by0:by1,bx0:bx1];X,Y=np.meshgrid(np.arange(bx0,bx1),np.arange(by0,by1))
  if line:
    q=np.full(X.shape,1e9);y=np.zeros(X.shape);l=np.broadcast_to(lv,(len(p),))
    for a in range(len(p)-1):
      d=p[a+1]-p[a];t=np.clip(((X-p[a][0])*d[0]+(Y-p[a][1])*d[1])/max(d@d,1e-9),0,1);r=np.hypot(X-p[a][0]-d[0]*t,Y-p[a][1]-d[1]*t)*S
      y=np.where(r<q,l[a]+(l[a+1]-l[a])*t,y);q=np.minimum(q,r)
    q=np.maximum(q-line/2,0);lv=y
  else:
    m=np.zeros(((by1-by0)*8,(bx1-bx0)*8),np.uint8);cv2.fillPoly(m,[np.round((p-[bx0,by0])*8).astype(int)],1)
    q=cv2.distanceTransform(1-m,cv2.DIST_L2,5)[::8,::8]*S/8
  hh=h[s];o=np.maximum(q-keep,0);cut=lv+(o*bank if soft>1 else np.minimum(o,7)*soft+np.maximum(o-7,0)*bank)
  lift=np.where(o<(7 if soft>1 else 16),lv-o*soft,-99)
  h[s]=np.where(o<=0,lv,np.where(hh>lv,np.minimum(hh,cut),np.maximum(hh,lift)));road[s]=np.maximum(road[s],mark*np.clip(1.6-q/2.5,0,1))
def trail(pts,step=3.,grade=.55,first=None,flat=()):
  """Đường mòn: cao độ bám sườn nhưng không dốc quá `grade`."""
  o=[np.array(pts[0],float)]
  for a,b in zip(pts,pts[1:]):
    a=np.array(a,float);b=np.array(b,float);n=max(1,round(np.hypot(*(b-a))/step));o+=[a+(b-a)*k/n for k in range(1,n+1)]
  o=np.array(o);y=cv2.remap(h.astype(np.float32),((o[:,0]-GX0)/S).astype(np.float32),((GZ1-o[:,1])/S).astype(np.float32),cv2.INTER_LINEAR).ravel();y=np.maximum(y,2.2)
  y=nd.gaussian_filter1d(y,2,mode='nearest')
  pin={0:first} if first is not None else {}
  if first is not None: y[0]=first
  for x,z in flat: # chỗ rẽ nhánh: chiếu nghỉ phẳng bán kính 6,5 m
    r=np.hypot(o[:,0]-x,o[:,1]-z);pin.update({int(k):y[r.argmin()] for k in np.nonzero(r<6.5)[0]})
  for it in range(600):
    for k,v in pin.items(): y[k]=v
    for k in range(1,len(y)):
      g=grade*np.hypot(*(o[k]-o[k-1]));d=y[k]-y[k-1]
      if abs(d)>g: e=(abs(d)-g)/2*np.sign(d);y[k]-=e;y[k-1]+=e
  for k,v in pin.items(): y[k]=v
  return o,y
for poly,lv in FLAT: patch(poly,lv,mark=1. if lv>0 and lv not in SOFT else 0.,soft=.16 if lv in SOFT else 1.5)
patch(VIET_HAI_ROAD,ROAD_Y-.12,line=ROAD_W,keep=2.5,bank=2.2)
trails=[]
for t in TRAILS:
  a=[q for u in trails for q in u if math.hypot(q[0]-t[0][0],q[1]-t[0][1])<1] # nhánh rẽ: bắt đầu đúng cao độ của đường chính
  o_,y_=trail(t,first=a[0][2] if a else None,flat=[u[0] for u in TRAILS if u[0] in t and (u is not t or a)]);patch([tuple(q) for q in o_],y_-.1,line=2.,keep=2.9 if a else 4.4,bank=2.4,mark=.4);trails.append([[round(float(a),2),round(float(b),2),round(float(c),2)] for (a,b),c in zip(o_,y_)])
# cát: miết phẳng gợn răng cưa giữa mặt bãi và nền nhà
hb=cv2.GaussianBlur(h,(0,0),1.5);k=(np.clip(1.6-ds/9,0,1)*(sd>1)*(h<3.4)*(hb<3.4)*(road<.05)).astype(np.float32);k=cv2.GaussianBlur(k,(0,0),.7);h=h*(1-k)+hb*k
# --- nối với lưới 30 m
C=coarse_at(*np.meshgrid(gx,gz));t=np.clip(edge/42,0,1);t=t*t*(3-2*t);h=h*t+C*(1-t)
h=np.clip(h,-12,240).astype(np.float32);log('độ cao',h.max())
# --- mặt nạ
gy,gx_=np.gradient(h,S);sl=np.hypot(gx_,gy)
rk=samp(cv2.GaussianBlur(rock,(0,0),1.2),gx,gz,MX0,MZ1,8,bv=.5)
n8=vnoise(38,31,3)
steep=np.clip((sl-.95)/.95,0,1)
rockm=np.clip(steep*.85+(rk-.62)*.9+.35*n8*steep+.25*n2*steep,0,1)*np.clip(1-sandy,0,1);rockm=np.maximum(rockm,np.clip(1-(h-SEA)/3.5,0,1)*(1-np.clip(sandy*1.5,0,1))*(edge>20))
rockm=cv2.GaussianBlur(rockm,(0,0),.7);rockm[dem<.0]=1
sandm=np.clip(1.25-ds/9,0,1)*(h<4.5);sandm=np.maximum(sandm,np.clip(w*1.3-.15,0,1)*(h<SEA))
for x,z,r in CLEAR:
  a=int((x-GX0)/S);b=int((GZ1-z)/S);q=np.s_[b-6:b+7,a-6:a+7];sandm[q]=np.maximum(sandm[q],np.clip((r+3-np.hypot(gx[a-6:a+7][None]-x,gz[b-6:b+7][:,None]-z))/5,0,1)*.85)
  rockm[q]*=1-sandm[q]
rockm*=1-road;sandm*=1-road
np.savez('/tmp/lanha_dbg.npz',h=h[::1],rock=(rockm*255).astype(np.uint8),sand=(sandm*255).astype(np.uint8),own=own)
# --- rừng: điểm cây theo lưới lệch, dày khép tán; thưa trên vách
def forest(ci,cj,H,rkc,sdc,rdc,ownc):
  r=np.random.default_rng(ci*1000+cj);st=5.2;n=int(CH/st)
  u,v=np.meshgrid(np.arange(n),np.arange(n));u=((u+r.uniform(0,1,u.shape))*st).ravel();v=((v+r.uniform(0,1,v.shape))*st).ravel()
  a=u/S;b=v/S;i=np.minimum(a.astype(int),63);j=np.minimum(b.astype(int),63);fu=a-i;fv=b-j
  tri=np.where(fu+fv<=1,H[j,i]+(H[j,i+1]-H[j,i])*fu+(H[j+1,i]-H[j,i])*fv,H[j+1,i+1]+(H[j+1,i]-H[j+1,i+1])*(1-fu)+(H[j,i+1]-H[j+1,i+1])*(1-fv))
  slope=np.hypot(H[j,i+1]-H[j,i],H[j+1,i]-H[j,i])/S;q=r.uniform(0,1,len(u))
  rr=rkc[j,i]/255.;oo=ownc[np.minimum((v/30).astype(int),7),np.minimum((u/30).astype(int),7)]
  base=(tri>1.6)&(sdc[j,i]<60)&(rdc[j,i]<.05)&oo
  keep=base&(rr<.45+.6*q)&(slope<1.7+2.2*q)
  # bụi bám vách: thưa, nhỏ, theo mảng
  cl=base&~keep&(tri>4)&(r.uniform(0,1,len(u))<np.clip(.16+.75*n8[cj*64+j,ci*64+i],.02,.65))
  sc=(.62+.50*r.uniform(0,1,len(u)))*np.clip(1.10-slope*.20,.5,1)*np.clip(.50+(tri-1.6)/14,.50,1)
  sc=np.where(cl,.26+.26*r.uniform(0,1,len(u)),sc);keep|=cl
  idx=np.nonzero(keep)[0];r.shuffle(idx)
  return np.stack([np.round(u*100),np.round(v*100),np.round((tri+12)*250),np.round(sc*30000)],1).astype(np.uint16)[idx].tobytes(),len(idx)
hu=np.round((h+12)*250).astype(np.uint16);ru=(rockm*255).astype(np.uint8);su=(sandm*255).astype(np.uint8);rd=(road*255).astype(np.uint8)
hq=hu/250.-12
chunks=[];ntree=0
for cj in range(NCZ):
  for ci in range(NCX):
    s=np.s_[cj*64:cj*64+65,ci*64:ci*64+65];ow=own[cj*8:cj*8+8,ci*8:ci*8+8]
    if not ow.any() or hq[s].max()<=-11.9: continue
    tr,nt=forest(ci,cj,hq[s],ru[s],su[s],road[s],ow);ntree+=nt
    # hiệu theo hàng để nén tốt
    raw=np.packbits(ow.ravel(),bitorder='little').tobytes()+hu[s].tobytes()+ru[s].tobytes()+su[s].tobytes()+rd[s].tobytes()+tr
    z=zlib.compress(raw,9);chunks.append((ci,cj,nt,len(raw),z))
json.dump(trails,open(HERE+'/trails.json','w'))
out=open(ROOT+'/data/lan_ha.bin','wb');out.write(struct.pack('<4sIIIff',b'LH01',NCX,NCZ,len(chunks),GX0,GZ1))
off=24+len(chunks)*20
for ci,cj,nt,n,z in chunks: out.write(struct.pack('<HHIIII',ci,cj,nt,n,off,len(z)));off+=len(z)
for c in chunks: out.write(c[4])
out.close();log('khối',len(chunks),'cây',ntree,'MB %.1f'%(off/1e6))
