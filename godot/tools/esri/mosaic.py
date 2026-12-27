import sys,os,math,json,io,subprocess,numpy as np
sys.path.insert(0,os.path.dirname(__file__))
from geo import *
from PIL import Image,ImageDraw
from concurrent.futures import ThreadPoolExecutor
C=os.path.expanduser('~/.cache/cat-ba-esri'); os.makedirs(C,exist_ok=True)  # ảnh chỉ để đo, không đưa vào game
def tile(z,x,y):
    f=f'{C}/{z}_{x}_{y}.jpg'
    if not os.path.exists(f) or os.path.getsize(f)<500:
        subprocess.run(['curl','-s','--retry','3','-o',f,f'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'])
    try:return np.asarray(Image.open(f).convert('RGB'))
    except Exception:return np.zeros((256,256,3),np.uint8)
def grid(x0,z1,x1,z0,res,zoom):
    """image in game axes: x0..x1 west-east, top z1"""
    w=int((x1-x0)/res);h=int((z1-z0)/res)
    X,Z=np.meshgrid(x0+(np.arange(w)+.5)*res,z1-(np.arange(h)+.5)*res)
    lon,lat=lonlat(X,Z);n=2**zoom*256
    px=(lon+180)/360*n;py=(1-np.arcsinh(np.tan(np.radians(lat)))/math.pi)/2*n
    tx0,tx1=int(px.min()//256),int(px.max()//256);ty0,ty1=int(py.min()//256),int(py.max()//256)
    jobs=[(zoom,a,b) for b in range(ty0,ty1+1) for a in range(tx0,tx1+1)]
    with ThreadPoolExecutor(12) as ex: T=list(ex.map(lambda j:tile(*j),jobs))
    M=np.zeros(((ty1-ty0+1)*256,(tx1-tx0+1)*256,3),np.uint8)
    for (_,a,b),t in zip(jobs,T): M[(b-ty0)*256:(b-ty0+1)*256,(a-tx0)*256:(a-tx0+1)*256]=t
    return Image.fromarray(M[np.clip((py-ty0*256).astype(int),0,M.shape[0]-1),np.clip((px-tx0*256).astype(int),0,M.shape[1]-1)])
if __name__=='__main__':
    x0,z1,x1,z0,res,zoom=[float(v) for v in sys.argv[1:7]];out=sys.argv[7]
    im=grid(x0,z1,x1,z0,res,int(zoom));d=ImageDraw.Draw(im)
    step=float(sys.argv[8]) if len(sys.argv)>8 else 500
    if len(sys.argv)<=9:
        p=json.load(open('chain.json'))['points']
        d.line([((a-x0)/res,(z1-b)/res) for a,b in p],fill=(255,0,0),width=1)
    g=math.ceil(x0/step)*step
    while g<x1: d.line([((g-x0)/res,0),((g-x0)/res,8)],fill=(255,255,0));d.text(((g-x0)/res+2,8),str(int(g)),fill=(255,255,0));g+=step
    g=math.ceil(z0/step)*step
    while g<z1: d.line([(0,(z1-g)/res),(8,(z1-g)/res)],fill=(255,255,0));d.text((10,(z1-g)/res-5),str(int(g)),fill=(255,255,0));g+=step
    im.save(out)
