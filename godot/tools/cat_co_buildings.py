"""Công trình quanh Cát Cò: chia khối, màu, số tầng (ESTIMATED theo ảnh và video) -> data/cat_co_buildings.json."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cat_co_beach as cb
import json
H=dict(buildingType="hotel",tourism="hotel",windowStyle=0,hip=True,roofColor="#5f6a74")
def part(ring,**k): return {"ring":[list(p) for p in ring]+[list(ring[0])],**k}
F=lambda ring,**k:part(ring,custom="flamingo",buildingType="hotel",tourism="hotel",**k)
D={
"status":"Footprint: OSM/Overture (chỉ chia theo góc gãy có sẵn của footprint). ESTIMATED theo video người dùng gửi và ảnh Esri: màu, số tầng các khối OSM không ghi tầng, chỗ chia khối. Flamingo 1 và 2: 17 tầng theo OSM. Hôtel Perle d'Orient: 10 tầng đếm trên ảnh chụp công khai (vinpearl.com), ESTIMATED.",
"sources":["OpenStreetMap","Overture Maps","Esri World Imagery z18","TikTok @ninhhieu_review_catba (khung hình)","TikTok @manhvu1996hp (khung hình)"],
"hide":["overture/8b6f4e20-178b-426f-901c-79eb1405f8b7","overture/d98b4ce5-646f-4bca-927a-ecf5403d9437","overture/07889f0c-0516-4846-acf9-7801595607e8","overture/ae160b05-64e8-4778-a5f9-be21b5cc15c2", *cb.GONE],
"split":{
 "way/1195230350":[dict(keep=True,custom="perle",buildingType="hotel",tourism="hotel",levels=10,facadeColor="#f1eee7",roofColor="#8f8b84")],
 "way/1195233266":[dict(keep=True,heightMeters=3.6,facadeColor="#e6dccb",windowStyle=1,hip=True,roofColor="#c4623f")],
 "overture/d7bcbb9f-4b8a-4f78-b947-b62505330e88":[dict(keep=True,heightMeters=3.6,facadeColor="#d8c7ae",windowStyle=1,hip=True,roofColor="#c4623f")],
 "overture/0c344a35-34b8-474b-bd23-b75e17dbcb38":[dict(keep=True,heightMeters=6.4,facadeColor="#7a5a43",windowStyle=1,hip=True,roofColor="#c25a3c")],
 "overture/9063683c-9d2a-4b47-8d60-792834da1d7d":[dict(keep=True,heightMeters=3.4,facadeColor="#d9d2c2",windowStyle=1,hip=True,roofColor="#8d8f92")],
 "way/1275458584":[
  F([(596.71,-994.92),(591.51,-985.18),(588.19,-977.53),(581.2,-966.64),(562.31,-979.12),(547.11,-1001.67),(552.47,-1015.92)],levels=17,facadeColor="#6fa3bd",band="#e9eff0",under="#8fc3d8",wide=[3,10],accents=["#e8862b","#f0c52e","#2f86c9","#2fb5a6","#d63f7d","#c93a36"],
    roof=[[562,-1003,11,8]]),
  part([(547.11,-1001.67),(529.48,-1026.37),(539.53,-1032.53),(552.47,-1015.92)],heightMeters=11.2,facadeColor="#c9cfd0",name=None)],
 "way/1460512345":[
  F([(686.03,-840.19),(695.21,-846.63),(704.5,-852.4),(667.49,-907.34),(658.9,-919.46),(639.46,-905.84),(642.58,-902.79),(667.98,-864.2)],levels=17,facadeColor="#a9ad4c",band="#d3d579",under="#a5a95a",wide=[14],accents=["#d63f7d","#2f86c9","#e8862b"],roof=[[676,-872,22,8]]),
  F([(704.5,-852.4),(736.36,-872.09),(720.5,-895.3),(688.3,-876.0)],levels=14,facadeColor="#8f9446",band="#d3d579",under="#a5a95a",wide=[4],accents=["#2f86c9","#d63f7d"],roof=[[708,-866,13,11]],name=None),
  part([(688.3,-876.0),(720.5,-895.3),(703.16,-920.77),(688.49,-920.93),(667.49,-907.34)],levels=3,facadeColor="#bfc0ae",name=None)],
 "way/1460512344":[
  F([(806.05,-754.8),(817.06,-746.21),(836.75,-742.22),(839.92,-760.27),(819.12,-766.03),(791.87,-797.42),(784.06,-790.72),(778.78,-786.18)],levels=17,facadeColor="#b8b1a0",band="#e6e1d5",under="#b9b3a4",wide=[9],accents=["#cfc6b2"],roof=[[810,-762,14,8]])],
 "way/1275458585":[
  part([(389.74,-1013.08),(379.07,-1009.84),(372.05,-1032.62),(372.0,-1033.3),(385.67,-1033.24)],heightMeters=16.0,facadeColor="#bf7288",**H),
  part([(372.0,-1033.3),(371.69,-1039.72),(371.75,-1040.6),(385.09,-1040.56),(387.85,-1040.59),(388.75,-1033.07),(385.67,-1033.24)],heightMeters=18.6,facadeColor="#57aaa4",**H),
  part([(371.75,-1040.6),(374.57,-1061.86),(386.4,-1061.84),(385.09,-1040.56)],heightMeters=16.0,facadeColor="#d9a637",**H)],
 "way/1275458586":[
  part([(390.0,-984.3),(379.27,-1002.39),(388.64,-1009.58),(400.73,-991.97)],heightMeters=16.0,facadeColor="#74a893",**H),
  part([(400.73,-991.97),(402.88,-993.68),(408.24,-988.28),(405.7,-986.54),(395.33,-977.75),(390.67,-983.15),(390.0,-984.3)],heightMeters=18.6,facadeColor="#d98482",**H),
  part([(405.7,-986.54),(421.36,-973.1),(414.93,-964.03),(395.33,-977.75)],heightMeters=16.0,facadeColor="#bf7288",**H)],
 "way/494166586":[
  part([(420.22,-968.23),(430.83,-981.7),(443.03,-972.21),(432.42,-958.74)],heightMeters=16.0,facadeColor="#b8483d",**H),
  part([(430.83,-981.7),(441.43,-995.16),(453.63,-985.67),(443.03,-972.21)],heightMeters=16.0,facadeColor="#d9b02f",**H)],
 "way/1573793184":[dict(keep=True,heightMeters=4.2,facadeColor="#ece9e1",windowStyle=1)],
 "overture/d2a2a7cb-fe72-4119-ac9b-8ab332cfbdfb":[dict(keep=True,heightMeters=10.0,facadeColor="#d9a637",**H)],
 "overture/19ded8f7-b9a4-4024-bea9-92678de4f5b0":[dict(keep=True,heightMeters=4.6,facadeColor="#cbb999",windowStyle=1,hip=True,roofColor="#9a8a6d")],
 "overture/f313d396-c9f3-4e53-b5a9-636674460b7f":[dict(keep=True,heightMeters=4.6,facadeColor="#cbb999",windowStyle=1,hip=True,roofColor="#9a8a6d")],
 "overture/4d919b35-698d-4ff0-a9b3-41e3d542b177":[dict(keep=True,heightMeters=6.5,facadeColor="#d6cfbf",windowStyle=1,hip=True,roofColor="#6d5a4c")],
},
"restaurant":{"note":"Nhà hàng tròn ba tầng cạnh sân quay xe: hình mái theo Esri, kiểu dáng theo video; cao độ ESTIMATED",
 "tier":[(482.7,-1050.2),(478.5,-1054.4),(476.8,-1060.4),(478.5,-1067.2),(482.7,-1071.1),(488.7,-1072.8),(497.2,-1072.3),(504.8,-1068.9),(510.5,-1063.5),(509.9,-1054.4),(503,-1047)],
 "leaf":[(485.3,-1023),(481.9,-1028.9),(481.4,-1036.6),(484.1,-1044.2),(488.7,-1050.2),(492.1,-1055.3),(497.2,-1051.9),(501.4,-1047.6),(500.9,-1040),(498,-1034),(492.1,-1028.1)],
 "y":[7.25,10.9,14.6,18.6]},
"canopy":{"note":"Mái che sọc màu ở sảnh Flamingo 1 (Esri + video)","ring":[(531.5,-1024.7),(538.8,-1014.5),(549,-1019.6),(541.4,-1029.8)],"floor":14.6,"top":20.2},
"buses":{"note":"Xe điện vàng đỗ ở sân quay xe (TRANG TRÍ, theo video)","spots":[[523.4, -1038.6, 20], [524.4, -1041.4, 20], [525.4, -1044.2, 20], [526.2, -1047.0, 20]]},
"bikes":{"note":"Hàng xe máy mép sân (TRANG TRÍ, theo video)","from":[533.8,-1041],"to":[527.5,-1055.5],"count":17}}
json.dump(D,open(os.path.join(cb.here,'cat_co_buildings.json'),'w'),ensure_ascii=False,indent=1)
