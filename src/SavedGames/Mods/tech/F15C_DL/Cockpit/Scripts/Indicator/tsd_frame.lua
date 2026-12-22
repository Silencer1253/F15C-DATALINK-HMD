-- TSD frame (2.0), drawn over the map, under the shared SIT symbols:
--   range ring around ownship (radius = the selected range) and a dashed
--   half-range ring, both cut at the glass edge for the CNTR and DCTR
--   positions; a north pointer on the ring (heading up); magnetic heading
--   in a box at the top; legends PB 3 MAP (boxed while on), PB 4 BRT + level.
-- map: what tsd_map.lua found (no tiles -> "NO CHARTS" while MAP is on).
return function(L,cfg,map)
local T="F15DL_TSD"
local PB=cfg.pb
local R=cfg.compass
local g=cfg.glass
local function inside(x,y) return x>=-g and x<=g and y>=-g and y<=g end
-- circle around (0,oy) as segments kept where both ends are on the glass
local function ring(oy,r,n,dash)
    local s={}
    for i=0,n-1 do
        if not dash or i%2==0 then
            local a,b=2*math.pi*i/n,2*math.pi*(i+1)/n
            local x1,y1,x2,y2=r*math.sin(a),oy+r*math.cos(a),r*math.sin(b),oy+r*math.cos(b)
            if inside(x1,y1) and inside(x2,y2) then s[#s+1]={x1,y1,x2,y2} end
        end
    end
    return s
end
for _,mode in ipairs({{"C",0,{-.5,.5}},{"D",-cfg.decenter,{.5,1.5}}}) do
    local p,c=L.gate({{"F15DL_DCTR",mode[3][1],mode[3][2]}})
    L.line("F15DL_TSD_RING_"..mode[1],T,ring(mode[2],R,144),L.WHITE,p,c)
    L.line("F15DL_TSD_HALF_"..mode[1],T,ring(mode[2],R/2,64,true),L.WHITE,p,c,{nohalo=true})
end
-- north pointer: a small triangle with N on the ring. It shows the map's
-- north (turned with the map) while the position is current, else magnetic
-- north from the cockpit heading.
local own=L.mover("F15DL_TSD_OWN",T,nil,"F15DL_OWN_Y")
for _,v in ipairs({{"MAP","F15DL_MAP_ROT",1,{.5,1.5}},{"MAG","F15DL_HDG",math.pi/180,{-.5,.5}}}) do
    local name="F15DL_TSD_NORTH_"..v[1]
    L.node(name,own,{0,0},{"F15DL_MAP_POS",v[2]},{{"parameter_in_range",0,v[4][1],v[4][2]},{"rotate_using_parameter",1,v[3]}})
    L.fill(name.."_TRI",name,{{-0.024,R-0.002},{0.024,R-0.002},{0,R+0.040}},L.WHITE)
    L.text(name.."_N",name,0,R+0.085+0.47*0.046*math.max(0,L.TS-1),0.046,L.WHITE,"CenterCenter","N",nil,{v[2]},{{"rotate_using_parameter",0,-v[3]}},L.PASSES_LIGHT)
end
-- heading box
L.value_text("F15DL_TSD_HDG",T,0,0.905,0.052,L.WHITE,"CenterCenter","%03.0f","F15DL_HDG",{{"F15DL_OWN_OK",.5,1.5}})
L.line("F15DL_TSD_HDG_BOX",T,L.box(0,0.905,0.085*L.TS,0.040*L.TS),L.WHITE,nil,nil,{nohalo=true})
-- legends
L.legend("F15DL_LEG_MAP",T,PB[3][1],PB[3][2],"MAP",nil,{{"F15DL_MAP_ON",.5,1.5}})
L.legend("F15DL_LEG_BRT",T,PB[4][1],PB[4][2]+0.03,"BRT")
-- the level under the BRT letters (3 letters of the side-rail size, see L.legend)
local side=math.min(L.TS,L.TS_SIDE or L.TS)
local brt_y=math.min(PB[4][2]-0.13,PB[4][2]+0.03-1.5*L.LEGEND*side*1.12-0.47*0.046*L.TS-0.01)
L.value_text("F15DL_LEG_BRT_N",T,PB[4][1],brt_y,0.046,L.WHITE,"CenterCenter","%.0f","F15DL_MAP_BRT",{})
-- map status
if map.tiles==0 and map.why~="OFF" then
    local p,c=L.gate({{"F15DL_MAP_ON",.5,1.5}})
    L.text("F15DL_TSD_NOCHARTS",T,0,0.62,0.046,L.AMBER,"CenterCenter","NO CHARTS",nil,p,c)
elseif map.tiles>0 then
    local p,c=L.gate({{"F15DL_MAP_ON",.5,1.5},{"F15DL_MAP_POS",-.5,.5}})
    L.text("F15DL_TSD_NOPOS",T,0,0.62,0.046,L.AMBER,"CenterCenter","NO POSITION",nil,p,c)
end
end
