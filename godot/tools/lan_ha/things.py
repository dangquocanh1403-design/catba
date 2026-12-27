"""Bước 3: data/lan_ha.json: bè, nhà nổi, tàu neo (rafts.json), luồng tàu, chỗ cập bến, đường mòn, phao. Chạy sau build.py: python3 tools/lan_ha/things.py"""
import math,os,sys,json,heapq,numpy as np,cv2
from scipy import ndimage as nd
H=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,H);from places import *
ROOT=os.path.dirname(os.path.dirname(H));R=json.load(open(H+'/rafts.json'));rng=np.random.default_rng(7);C=5.
land=cv2.imread(H+'/land.png',0)>127;X0,Z1=-1500,9300
CLEAR=[(3195,40,70),(1790,6190,60),(5205,8165,40),(5226,7990,40),(5800,6975,45)] # vùng nước thuyền cập: bỏ bè/tàu trong bán kính
cl=lambda x,z:any(np.hypot(x-a,z-b)<r for a,b,r in CLEAR)
rafts=[]
for r in R['rafts']:
  if cl(*r['at']): continue
  g={(i,j):k for i,j,k in r['cells']};houses=[];seen=set()
  for q in sorted(g):
    if g[q]<2 or q in seen: continue
    st=[q];comp=[]
    while st:
      c=st.pop()
      if c in seen or g.get(c,0)<2: continue
      seen.add(c);comp.append(c)
      st+=[(c[0]+1,c[1]),(c[0]-1,c[1]),(c[0],c[1]+1),(c[0],c[1]-1)]
    a=np.array(comp);lo=a.min(0);hi=np.minimum(a.max(0),lo+3);k=np.bincount([g[c] for c in comp],minlength=5).argmax()
    houses.append([float((lo[0]+hi[0])/2),float((lo[1]+hi[1])/2),int(hi[0]-lo[0]+1),int(hi[1]-lo[1]+1),int(k)])
  if not houses and len(g)>=5: # bè nào cũng có chòi trông cá (ảnh chụp làng bè Cái Bèo): chỗ đặt ESTIMATED
    q=sorted(g)[rng.integers(len(g))];houses.append([float(q[0]),float(q[1]),1,1,int(rng.choice([2,2,3,4]))])
  for h in houses:
    for i in range(int(h[0]-h[2]/2+.5),int(h[0]+h[2]/2+.5)):
      for j in range(int(h[1]-h[3]/2+.5),int(h[1]+h[3]/2+.5)): g[(i,j)]=5
  rafts.append({"at":r['at'],"a":r['a'],"cells":[[i,j,1 if k>=1 else 0] for (i,j),k in sorted(g.items())],"houses":houses})
ships=[s for s in R['ships'] if not cl(s[0],s[1]) and min(math.hypot(s[0]-t[0],s[1]-t[1]) for t in SHIPS)>14]+SHIPS
# --- luồng: lưới 15 m, xa bờ thì rẻ, tránh bè tàu
G=15;NX,NZ=840,900;GX,GZ=-600,9000 # x -600..12000
occ=np.zeros_like(land,np.uint8)
def dot(x,z,r): cv2.circle(occ,(int((x-X0)/2),int((Z1-z)/2)),int(r/2),1,-1)
for r in rafts:
  t=np.radians(r['a']);u=np.array([np.cos(t),np.sin(t)]);v=np.array([-u[1],u[0]])
  for i,j,_ in r['cells']: dot(*(np.array(r['at'])+u*i*C+v*j*C),6)
for s in ships: dot(s[0],s[1],s[3]/2+3)
for a,b in [((1390,810),(1545,1145)),((1340,650),(1485,780))]: pass
ex=np.arange(NX)*G+GX;ez=GZ-np.arange(NZ)*G;XX,ZZ=np.meshgrid(ex,ez)
far=cv2.distanceTransform((~(land|(occ>0))).astype(np.uint8),cv2.DIST_L2,5)*2
ii=((XX-X0)/2).astype(int);jj=((Z1-ZZ)/2).astype(int);ok=(ii>=0)&(jj>=0)&(ii<land.shape[1])&(jj<land.shape[0])
d=np.where(ok,far[np.clip(jj,0,land.shape[0]-1),np.clip(ii,0,land.shape[1]-1)],0)
cost=np.where(d<11,1e9,1+np.clip((70-d)/20,0,3)**2)
def way(a,b):
  n=lambda p:(int(round((GZ-p[1])/G)),int(round((p[0]-GX)/G)));s,e=n(a),n(b);best={s:0};prev={};h=[(0,s)]
  while h:
    f,q=heapq.heappop(h)
    if q==e: break
    g=best[q]
    if f-np.hypot(q[0]-e[0],q[1]-e[1])>g+1e-6: continue
    for dj in(-1,0,1):
      for di in(-1,0,1):
        p=(q[0]+dj,q[1]+di)
        if p==q or not(0<=p[0]<NZ and 0<=p[1]<NX): continue
        c=cost[p]
        if c>1e8 and max(abs(p[0]-e[0]),abs(p[1]-e[1]))>5 and max(abs(p[0]-s[0]),abs(p[1]-s[1]))>5: continue
        ng=g+min(c,30)*np.hypot(dj,di)
        if ng<best.get(p,1e18): best[p]=ng;prev[p]=q;heapq.heappush(h,(ng+np.hypot(p[0]-e[0],p[1]-e[1]),p))
  o=[e]
  while o[-1]!=s: o.append(prev[o[-1]])
  P=np.array([[GX+c*G,GZ-r*G] for r,c in o[::-1]],float)
  P=nd.gaussian_filter1d(P,3,axis=0,mode='nearest') if len(P)>12 else P
  P[0]=a;P[-1]=b
  k=cv2.approxPolyDP(P.astype(np.float32).reshape(-1,1,2),4,False).reshape(-1,2);return [[round(float(x),1),round(float(z),1)] for x,z in k]
dist=lambda P:sum(np.hypot(P[i+1][0]-P[i][0],P[i+1][1]-P[i][1]) for i in range(len(P)-1))
routes=[]
for rid,name,stops in ROUTES:
  P=[]
  for a,b in zip(stops,stops[1:]):
    q=way(a,b);P+=q if not P else q[1:]
  P=[list(p) for p in PORT_GATE]+P[1:] if tuple(stops[0])==tuple(PORT_GATE[-1]) else P
  routes.append({"id":rid,"name":name,"points":P,"metres":int(dist(P))})
  L=[min(far[int((Z1-z)/2),int((x-X0)/2)] for x,z in zip(np.linspace(p[0],q[0],20),np.linspace(p[1],q[1],20))) for p,q in zip(P,P[1:])]
  print(rid,len(P),'điểm',int(dist(P)),'m, hẹp nhất cách bờ/bè %.0f m'%min(L[:-1] or [0]))
trails=json.load(open(H+'/trails.json'))
out={"note":"tools/lan_ha/things.py. Tọa độ game: x Đông, z Bắc (m).","rafts":rafts,"ships":ships,"routes":routes,"landings":LANDINGS,"trails":trails,"road":VIET_HAI_ROAD,"road_y":ROAD_Y,"road_w":ROAD_W,"ponds":PONDS,"tunnels":TUNNELS,"place":PLACE,"stops":STOPS}
json.dump(out,open(ROOT+'/data/lan_ha.json','w'),ensure_ascii=False,separators=(',',':'))
print(len(rafts),'bè',sum(len(r['cells']) for r in rafts),'ô',sum(len(r['houses']) for r in rafts),'nhà nổi',len(ships),'tàu',os.path.getsize(ROOT+'/data/lan_ha.json')//1024,'KB')
