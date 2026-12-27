"""Bước 1b (chỉ khi đo lại từ ảnh; sau extract.py): bè nổi theo đúng hình trên ảnh Esri thành lưới ô 5 m, tàu neo theo vị trí, hướng, cỡ. Ghi rafts.json."""
import sys,os,json,numpy as np,cv2
from scipy import ndimage as nd
W=sys.argv[1];H=os.path.dirname(os.path.abspath(__file__));X0,Z1=-1500,9300
M=np.load(W+'/esri1.npy',mmap_mode='r');fl=np.load(W+'/float2.npy').astype(bool);land=cv2.imread(H+'/land.png',0)>127
fl=nd.binary_closing(fl&~land,iterations=2);lab,n=nd.label(fl);C=5.0
raft=[];ship=[]
for x,z,L,B,a,area,br,rgb,shore in json.load(open(H+'/floating.json')):
  if x<1200 and z<2900 and z>-1600 or (600<x<1700 and -300<z<1300) or x>11300 or z>9000: continue
  if L>200 or B>130 or area>9000: 
    if not(1700<x<2400 and 900<z<1400): continue
  t=np.radians(a);u=np.array([np.cos(t),np.sin(t)]);v=np.array([-u[1],u[0]])
  if L/max(B,.1)>2.15 and L<62 and B<14:
    if B<3 and L>16 or br<45 or (shore<14 and br<95): continue
    R,G,Bl=rgb;ship.append([round(x,1),round(z,1),round(a,1),round(L*.93,1),round(min(B*.85,L*.25),1),int(br),int(R-Bl)]);continue
  if area<60 or L<7 or shore<10 and area<300: continue
  if area/(L*B)<.30 and L>40 and B<25: continue # vệt bọt, mép thủy triều
  cells=[];ni=int(L/C/2+1.5);nj=int(B/C/2+1.5)
  for i in range(-ni,ni+1):
    for j in range(-nj,nj+1):
      g=np.stack(np.meshgrid(np.arange(-2,3),np.arange(-2,3)),-1).reshape(-1,2)
      q=np.array([x,z])+u*(i*C)+v*(j*C);P=q+g[:,:1]*u+g[:,1:]*v
      r=np.clip(((Z1-P[:,1])/2).astype(int),0,fl.shape[0]-1);c=np.clip(((P[:,0]-X0)/2).astype(int),0,fl.shape[1]-1)
      if fl[r,c].mean()<.62 or land[r,c].any(): continue
      col=np.array(M[np.clip((Z1-P[:,1]).astype(int),0,M.shape[0]-1),np.clip((P[:,0]-X0).astype(int),0,M.shape[1]-1)],float).mean(0)
      s=col.sum()/3;k=0
      if col[0]>col[1]*1.13 and s>70: k=2 # mái đỏ
      elif col[2]>col[0]*1.18 and s>85: k=3 # mái xanh dương
      elif s>150: k=4 # mái tôn sáng
      elif s>112: k=1 # sàn ván
      cells.append([i,j,k])
  lit=sum(c[2]>0 for c in cells)
  if 1.75<L/B and 16<L<62 and B<21 and lit>=.3*max(len(cells),1) and br>105: # tàu kèm bóng đổ
    ship.append([round(x,1),round(z,1),round(a,1),round(L*.92,1),round(L*.23,1),int(br),int(rgb[0]-rgb[2])]);continue
  if len(cells)>=2: raft.append({"at":[round(x,1),round(z,1)],"a":round(a,1),"cells":cells})
print(len(raft),'bè',sum(len(r['cells']) for r in raft),'ô',np.bincount([c[2] for r in raft for c in r['cells']]),len(ship),'tàu')
json.dump({"rafts":raft,"ships":ship},open(H+'/rafts.json','w'),separators=(',',':'))
# ảnh kiểm tra
def pic(x0,z1,x1,z0,k=2):
  o=np.array(M[int(Z1-z1):int(Z1-z0),int(x0-X0):int(x1-X0),::-1]);o=cv2.resize(o,None,fx=k,fy=k)
  col=[(120,120,120),(0,200,255),(0,0,255),(255,80,0),(255,255,255)]
  for r in raft:
    t=np.radians(r['a']);u=np.array([np.cos(t),np.sin(t)]);v=np.array([-u[1],u[0]])
    for i,j,c in r['cells']:
      q=np.array(r['at'])+u*i*C+v*j*C;P=[q+u*s*2.4+v*w*2.4 for s,w in((-1,-1),(1,-1),(1,1),(-1,1))]
      cv2.polylines(o,[np.array([[(p[0]-x0)*k,(z1-p[1])*k] for p in P],int)],True,col[c],1)
  for x,z,a,L,B,*_ in ship:
    t=np.radians(a);u=np.array([np.cos(t),np.sin(t)]);v=np.array([-u[1],u[0]])
    P=[np.array([x,z])+u*s*L/2+v*w*B/2 for s,w in((-1,-1),(1,-1),(1,1),(-1,1))];cv2.polylines(o,[np.array([[(p[0]-x0)*k,(z1-p[1])*k] for p in P],int)],True,(255,0,255),2)
  return o
cv2.imwrite('/tmp/k1.jpg',np.hstack([pic(2950,5560,3250,5260,3),pic(1700,1400,2150,950,2)]))
cv2.imwrite('/tmp/k2.jpg',np.hstack([pic(1900,5300,2800,4400,1),pic(4700,7500,5600,6600,1)]))
