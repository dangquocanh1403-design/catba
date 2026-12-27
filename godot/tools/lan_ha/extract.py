"""Bước 1 (chỉ chạy khi cần đo lại từ ảnh): mặt nạ đất/nước 2 m, độ lộ đá 8 m, cát 2 m, vật nổi, DEM 30 m của vịnh Lan Hạ.
Cần thư mục làm việc có esri1.npy (ảnh Esri 1 m), land2.npy, float2.npy, dem10.npy. Ảnh chỉ để đo, không đưa vào game."""
import sys,os,json,numpy as np,cv2
from scipy import ndimage as nd
W=sys.argv[1];OUT=os.path.dirname(os.path.abspath(__file__));X0,Z1=-1500,9300
M=np.load(W+'/esri1.npy');H,Wd=M.shape[:2]
land=np.load(W+'/land2.npy');flo=np.load(W+'/float2.npy');beach=np.load(W+'/beach.npy').astype(bool)
Mh=cv2.resize(M,(Wd//2,H//2),interpolation=cv2.INTER_AREA).astype(np.float32)
R,G,B=Mh[...,0],Mh[...,1],Mh[...,2];S=R+G+B
# cát: sáng, ấm, sát nước
near=nd.distance_transform_edt(land)<14
dbeach=nd.distance_transform_edt(~beach)<14
sand=near&((S>400)&(R>B*1.12)&dbeach|(S>330)&(R>B*1.25)&(R>G*1.08))
sand=nd.binary_opening(nd.binary_closing(sand,iterations=2),iterations=1)
lab,n=nd.label(sand);sz=np.bincount(lab.ravel());k=sz>28;k[0]=False;sand=k[lab]
# cát nằm sát nước mới tính, thêm polygon bãi OSM phần sáng
print('cat',sand.sum()*4,'m2',(np.unique(nd.label(sand)[0]).size))
# đá lộ: ít xanh, so với trung bình vùng (hai cảnh ảnh khác tông màu)
m=(land&~sand&(S>70)).astype(np.float32)
g=(2*G-R-B)/np.maximum(S,1)
def blur(a,s): return cv2.GaussianBlur(a,(0,0),s)
mu=blur(g*m,120)/np.maximum(blur(m,120),1e-3);sd=np.sqrt(np.maximum(blur((g-mu)**2*m,120)/np.maximum(blur(m,120),1e-3),1e-6))
rock=np.clip(0.42-(g-mu)/sd*0.33+(S-blur(S*m,60)/np.maximum(blur(m,60),1e-3))/260,0,1)*m
rock=blur(rock,1.6)/np.maximum(blur(m,1.6),1e-2)
rock=cv2.resize(np.where(land,rock,0.5),(Wd//8,H//8),interpolation=cv2.INTER_AREA)
cv2.imwrite(OUT+'/rock.png',(np.clip(rock,0,1)*255).astype(np.uint8))
cv2.imwrite(OUT+'/land.png',land.astype(np.uint8)*255,[cv2.IMWRITE_PNG_BILEVEL,1])
cv2.imwrite(OUT+'/sand.png',sand.astype(np.uint8)*255,[cv2.IMWRITE_PNG_BILEVEL,1])
D=np.load(W+'/dem10.npy') # x -3000.., z 8500..-8500, 10 m
np.save(OUT+'/dem20.npy',np.round(cv2.resize(D[:,100:1500],None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA)*10).astype(np.int16))
# vật nổi
sea=~land;far=nd.distance_transform_edt(sea)
lab,n=nd.label(nd.binary_closing(flo&sea,iterations=1));obj=nd.find_objects(lab);out=[]
Lum=Mh.max(-1)
bg=cv2.medianBlur(np.clip(S/3,0,255).astype(np.uint8),51).astype(np.float32)
for i,s in enumerate(obj):
  mm=lab[s]==i+1;a=mm.sum()*4
  if a<36 or a>60000: continue
  ys,xs=np.nonzero(mm);y=ys+s[0].start;x=xs+s[1].start
  con=np.abs(S[y,x]/3-bg[y,x]);bright=np.percentile(S[y,x],85)/3
  if np.percentile(con,80)<13: continue
  (cx,cy),(w,h),ang=cv2.minAreaRect(np.stack([x,y],1).astype(np.float32))
  w,h=w*2+2,h*2+2
  if w<h: w,h=h,w;ang+=90
  # bớt viền do cửa sổ lọc
  w,h=w-5,h-5
  if h<1.2 or w<4: continue
  c=Mh[y,x][con>=np.percentile(con,60)].mean(0)
  out.append([round(X0+cx*2+1,1),round(Z1-cy*2-1,1),round(w,1),round(h,1),round(-ang%180,1),int(a),int(bright),[int(v) for v in c],round(float(far[int(cy),int(cx)]*2),0)])
json.dump(out,open(OUT+'/floating.json','w'));print('vat noi',len(out))
