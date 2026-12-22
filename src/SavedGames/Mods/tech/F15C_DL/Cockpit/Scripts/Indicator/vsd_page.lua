-- VSD page (2.0): a cover over FC3's upper-left radar display - housing with
-- the BIT legend, drawn in the look of the Falcon BMS F-15C VSD (textures made
-- by tools/make_vsd_bezel.py, no BMS file used).
-- Option 1 (f15dl_vsd = 1): the housing is a frame with a window where FC3's
-- own radar picture shows; the datalink picture lies on it as a separate
-- layer (Indicator/vsd_dl_page.lua, on FC3's RADAR-PLASHKA viewport).
-- Option 2: the housing has a square glass screen and on it the plugin's own
-- F-15C VSD of the reference pictures: B-scope grid, the
-- target data windows 1-4, BIT window, carets, scan limits, altitude coverage,
-- horizon, launch zone and ASE circle, plus the datalink picture in the F-15E
-- style. Display units: 1 DU = half the screen square (50 mm). Values:
-- Systems/vsd_layer.lua (F15VSD_*); the locked target's type name: the
-- status layer's character codes (F15DL_TYPE_*).
-- Stencil: level 5 on the cover, 6 inside the B-scope box.
dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(METERS)
local base=LockOn_Options.script_path
local cfg=dofile(base.."config.lua")
local geo=dofile(base.."Indicator/vsd_geometry.lua")
-- Optional offsets in Saved Games/DCS/Mods/tech/F15C_DL/geometry_user.lua:
-- vsd_x, vsd_y, vsd_z (metres, added) and vsd_pitch (degrees, added).
do
    local ok,user=pcall(dofile,base.."../../geometry_user.lua")
    if ok and type(user)=="table" then
        for _,k in ipairs({"x","y","z","pitch"}) do
            local v=user["vsd_"..k]
            if type(v)=="number" and v==v and math.abs(v)<0.2 then geo[k]=geo[k]+v end
        end
    end
end
local L=dofile(base.."Indicator/lib.lua")
L.setup(geo)
local opt=dofile(base.."options.lua")()
local type_info=dofile(base.."../../target_type.lua")
local GRID=0.875
local G={70,255,100,255}                          -- VSD green
local DL={{80,235,95,255},{255,64,52,255},{255,226,48,255}} -- datalink: friendly, hostile, unknown
local W=0.0080                                    -- line width (DU)
L.CHAR_W=0.27
local n=0
local function name(s) n=n+1;return "F15VSD_"..s.."_"..n end
local function line(parent,segs,color,width,params,controllers)
    local w=(width or W)*L.half
    L.line(name("L"),parent,segs,color or G,params,controllers,{width=w,halo=w*2.2,halo_alpha=40})
end
local function text(parent,x,y,size,label,align,color,gates)
    local p,c=L.gate(gates)
    L.text(name("T"),parent,x,y,size,color or G,align or "LeftCenter",label,nil,p,c,L.PASSES_LIGHT)
end
local function value(parent,x,y,size,param,format,align,gates,color)
    L.value_text(name("V"),parent,x,y,size,color or G,align or "LeftCenter",format,param,gates or {},L.PASSES_LIGHT)
end
local function node(parent,gates,pos)
    local p,c=L.gate(gates)
    return L.node(name("N"),parent,pos or {0,0},p,c)
end
local function mover(parent,xp,yp,gates) return L.mover(name("M"),parent,xp,yp,gates) end
local function fill(parent,pts,color,gates)
    local p,c=L.gate(gates)
    L.fill(name("F"),parent,pts,color or G,p,c)
end
local function circle_pts(r,k) local t={} for i=0,k-1 do local a=2*math.pi*i/k;t[#t+1]={r*math.sin(a),r*math.cos(a)} end return t end

-- pose chain
local root=CreateElement "ceSimple"
root.name="F15VSD_ORIGIN";root.collimated=false
root.controllers={{"set_origin_to_cockpit_shape"}}
Add(root);L.count=L.count+1
local anchor=CreateElement "ceSimple"
anchor.name="F15VSD_ANCHOR";anchor.parent_element="F15VSD_ORIGIN";anchor.collimated=false
anchor.init_pos={geo.x,geo.y,geo.z};anchor.init_rot={geo.roll,geo.yaw,geo.pitch}
Add(anchor);L.count=L.count+1
if opt.vsd==1 then
    -- option 1: the frame only, always shown
    local cover=CreateElement "ceTexPoly"
    cover.name="F15VSD_FRAME";cover.parent_element="F15VSD_ANCHOR";cover.collimated=false
    local verts={}
    for i,v in ipairs(geo.frame.vertices) do verts[i]={L.m(v[1]),L.m(v[2])} end
    cover.vertices=verts;cover.indices=geo.frame.indices;cover.tex_coords=geo.frame.tex_coords
    cover.material=MakeMaterial(base.."../../Textures/F15C_DL_VSD_FRAME.tga",{255,255,255,255})
    cover.use_mipfilter=true
    cover.h_clip_relation=h_clip_relations.NULL
    Add(cover);L.count=L.count+1
    if log and log.write then
        log.write("F15DL",log.INFO,string.format("VSD frame v%s built: %d elements, pose %.3f %.3f %.3f pitch %.2f; FC3 radar picture in the window",cfg.version,L.count,geo.x,geo.y,geo.z,geo.pitch))
    end
    return
end
local A=L.node("F15VSD",  "F15VSD_ANCHOR",{0,0},L.gate({{"F15VSD_ON",.5,1.5}}))

-- cover: the housing texture over FC3's whole screen window
local cover=CreateElement "ceTexPoly"
cover.name="F15VSD_COVER";cover.parent_element=A;cover.collimated=false
local verts={}
for i,v in ipairs(geo.vertices) do verts[i]={L.m(v[1]),L.m(v[2])} end
cover.vertices=verts;cover.indices=geo.indices;cover.tex_coords=geo.tex_coords
cover.material=MakeMaterial(base.."../../Textures/F15C_DL_VSD.tga",{255,255,255,255})
cover.use_mipfilter=true
cover.h_clip_relation=h_clip_relations.REWRITE_LEVEL;cover.level=5
Add(cover);L.count=L.count+1
-- B-scope box: stencil 6 inside
local hb=L.m(GRID+0.004)
L.stencil("F15VSD_BOX_MASK",A,{{-hb,hb},{hb,hb},{hb,-hb},{-hb,-hb}},{0,1,2,0,2,3},h_clip_relations.INCREASE_IF_LEVEL,5)

-- grid: frame, 30-degree azimuth lines, quarter-range lines, edge ticks
local g={}
for _,k in ipairs({-0.5,0,0.5}) do
    g[#g+1]={k*GRID,-GRID,k*GRID,GRID};g[#g+1]={-GRID,k*GRID,GRID,k*GRID}
end
for _,s in ipairs(L.box(0,0,GRID,GRID)) do g[#g+1]=s end
for k=-5,5 do if k~=0 then local y=k*5/30 g[#g+1]={-GRID,y,-GRID+0.045,y} end end
for _,a in ipairs({-20,-10,10,20}) do local x=a/60*GRID g[#g+1]={x,-GRID,x,-GRID+0.045} end
line(A,g,G,0.0070)

local R=node(A,{{"F15VSD_RDR",.5,1.5}})   -- radar on
-- antenna elevation caret, altitude coverage circles with altitudes (thousands)
local e=mover(R,nil,"F15VSD_ELC_Y",{{"F15VSD_ELC_ON",.5,1.5}})
line(e,{{-GRID+0.075,0.035,-GRID+0.02,0},{-GRID+0.02,0,-GRID+0.075,-0.035}})
for _,k in ipairs({"HI","LO"}) do
    local c=mover(R,nil,"F15VSD_COV_"..k.."_Y",{{"F15VSD_COV_ON",.5,1.5}})
    line(c,L.circle(-GRID-0.005,0,0.030,20),G,0.0070)
    value(c,-GRID+0.05,0,0.082,"F15VSD_COV_"..k,"%.0f","LeftCenter")
end
-- azimuth caret and scan limits on the bottom edge
local az=mover(R,"F15VSD_AZC_X",nil,{{"F15VSD_AZC_ON",.5,1.5}})
line(az,{{-0.035,-GRID+0.07,0,-GRID+0.005},{0,-GRID+0.005,0.035,-GRID+0.07}})
for _,k in ipairs({"L","R"}) do
    local s=mover(R,"F15VSD_SCAN_"..k,nil,{{"F15VSD_SCAN_ON",.5,1.5}})
    line(s,L.circle(0,-GRID,0.028,20),G,0.0070)
end
-- acquisition symbol (RWS / TWS)
local q=mover(R,"F15VSD_ACQ_X","F15VSD_ACQ_Y",{{"F15VSD_ACQ_ON",.5,1.5}})
line(q,{{-0.025,-0.045,-0.025,0.045},{0.025,-0.045,0.025,0.045}},G,0.010)

-- everything that may cross the box edge is clipped to it
L.clip=6
-- horizon line: two bars with the ends turned down, rolled and moved with pitch
local hr=L.node("F15VSD_HOR_R",A,{0,0},{"F15VSD_HOR_ON","F15VSD_HOR_ROT"},
    {{"parameter_in_range",0,.5,1.5},{"rotate_using_parameter",1,1}})
local hy=mover(hr,nil,"F15VSD_HOR_Y")
line(hy,{{-0.62,0,-0.13,0},{-0.62,0,-0.62,-0.06},{0.13,0,0.62,0},{0.62,0,0.62,-0.06}})
-- launch zone on the right edge, drawn as FC3's own VSD draws it: a
-- triangle (apex up) at RAERO, and a box from RTR down to RMIN against the
-- frame (its left side runs down to the bottom edge)
local D=node(R,{{"F15VSD_DLZ_ON",.5,1.5}})
line(mover(D,nil,"F15VSD_RAERO_Y"),L.polygon({{GRID-0.032,0.028},{GRID-0.005,-0.026},{GRID-0.059,-0.026}}))
line(mover(D,nil,"F15VSD_RTR_Y"),{{GRID-0.055,0,GRID,0},{GRID-0.055,0,GRID-0.055,-2*GRID}})
line(mover(D,nil,"F15VSD_RMIN_Y"),{{GRID-0.055,0,GRID,0}})
-- target range caret with the closure (window 2)
local rc=mover(R,nil,"F15VSD_RC_Y",{{"F15VSD_RC_ON",.5,1.5}})
line(rc,{{GRID-0.13,0.03,GRID-0.09,0},{GRID-0.09,0,GRID-0.13,-0.03}})
value(rc,GRID-0.145,0,0.09,"F15VSD_CLS","%.0f","RightCenter",{{"F15VSD_CLS_ON",.5,1.5}})
-- ASE circle and steering dot (AIM-7 / AIM-120 with a lock)
local ase=node(R,{{"F15VSD_ASE_ON",.5,1.5}})
for r=0.15,0.501,0.05 do
    line(ase,L.circle(0,0,r,48),G,0.008,L.gate({{"F15VSD_ASE_R",r-0.025,r+0.025}}))
end
fill(mover(ase,"F15VSD_DOT_X","F15VSD_DOT_Y"),circle_pts(0.022,12))
-- destination: triangle with the steerpoint number
local dst=mover(A,"F15VSD_DEST_X","F15VSD_DEST_Y",{{"F15VSD_DEST_ON",.5,1.5}})
line(dst,L.polygon({{0,0.045},{0.04,-0.025},{-0.04,-0.025}}))
value(dst,0,-0.075,0.075,"F15VSD_DEST_N","%.0f","CenterCenter")

-- contacts
local VEC={[2]=0.06,[3]=0.14,[4]=0.24}
local function star(r)
    local p={}
    for i=0,9 do local a=math.pi*i/5;local rr=i%2==0 and r or r*0.42;p[#p+1]={rr*math.sin(a),rr*math.cos(a)} end
    return p
end
for i=1,cfg.vsd_slots do
    local s="F15VSD_C"..i.."_"
    local c=mover(A,s.."X",s.."Y",{{s.."ON",.5,1.5}})
    -- own radar symbols (VSD)
    fill(c,{{-0.019,0.019},{0.019,0.019},{0.019,-0.019},{-0.019,-0.019}},G,{{s.."RS",.9,2.1}})
    line(c,L.box(0,0,0.032,0.022),G,0.009,L.gate({{s.."RS",2.9,4.1}}))
    fill(c,{{-0.022,0.072},{0.022,0.072},{0,0.040}},G,{{s.."RS",3.9,4.1}})
    local rot=L.node(name("ROT"),c,{0,0},{s.."ROT"},{{"rotate_using_parameter",0,1}})
    for rs,len in pairs(VEC) do
        local y0=rs==2 and 0.019 or 0.022
        line(rot,{{0,y0,0,y0+len}},G,0.009,L.gate({{s.."RS",rs-.1,rs+.1}}))
    end
    -- datalink symbols (F-15E): circle / triangle / square, dashed or solid,
    -- a star for the primary target; altitude above, heading tick
    for k=1,3 do
        local col=DL[k]
        local dn=node(c,{{s.."DL",k-.1,k+.1}})
        local shape=node(dn,{{s.."STAR",-.1,.1}})
        local solid=node(shape,{{s.."DASH",-.1,.1}})
        local dashed=node(shape,{{s.."DASH",.9,1.1}})
        if k==1 then
            line(solid,L.circle(0,0,0.048,24),col,0.009)
            line(dashed,L.dotted_circle(0,0,0.048,8),col,0.009)
        elseif k==2 then
            local tri={{0,0.058},{0.052,-0.032},{-0.052,-0.032}}
            line(solid,L.polygon(tri),col,0.009)
            line(dashed,L.dotted_polygon(tri,2),col,0.009)
        else
            local sq={{-0.042,0.042},{0.042,0.042},{0.042,-0.042},{-0.042,-0.042}}
            line(solid,L.polygon(sq),col,0.009)
            line(dashed,L.dotted_polygon(sq,2),col,0.009)
        end
        line(node(dn,{{s.."STAR",.9,1.1}}),L.polygon(star(0.058)),col,0.010)
        local dr=L.node(name("DR"),dn,{0,0},{s.."ROT"},{{"rotate_using_parameter",0,1}})
        line(dr,{{0,0.058,0,0.115}},col,0.009)
        value(dn,0,0.105,0.075,s.."ALT","%.0f","CenterCenter",{{s.."ALTON",.5,1.5}},col)
    end
end
-- aircraft ID under the primary target: the status layer's type-name codes
local id=mover(A,"F15VSD_ID_X","F15VSD_ID_Y",{{"F15VSD_ID_ON",.5,1.5},{"F15DL_TYPE_ON",.5,1.5}})
local PITCH,SIZE=0.044,0.068
local idc=L.node("F15VSD_ID_C",id,{0,0},{"F15DL_TYPE_X"},{{"move_left_right_using_parameter",0,0.5*PITCH/cfg.type_pitch*L.half}})
for slot=1,cfg.type_length do
    for k=1,#type_info.alphabet do
        local ch=type_info.alphabet:sub(k,k);local b=ch:byte()
        local p,c=L.gate({{"F15DL_TYPE_C"..slot,b-.1,b+.1}})
        L.text(name("ID"),idc,(slot-0.5)*PITCH,0,SIZE,G,"CenterCenter",ch,nil,p,c,L.PASS_ONE)
    end
end
L.clip=nil
L.stencil("F15VSD_BOX_CLEAR",A,{{-hb,hb},{hb,hb},{hb,-hb},{-hb,-hb}},{0,1,2,0,2,3},h_clip_relations.DECREASE_IF_LEVEL,6)

-- window 1: target KTAS, aspect (tens, L/R), heading; missile times; range
local T1,TS=0.935,0.102
local t=node(A,{{"F15VSD_TGT_ON",.5,1.5}})
value(t,-0.86,T1,TS,"F15VSD_TGT_KTAS","%.0f")
local asp=node(t,{{"F15VSD_TGT_ASP",-.1,18.1}})
value(asp,-0.60,T1,TS,"F15VSD_TGT_ASP","%02.0f")
text(asp,-0.485,T1,TS,"L",nil,nil,{{"F15VSD_TGT_SIDE",-.1,.1}})
text(asp,-0.485,T1,TS,"R",nil,nil,{{"F15VSD_TGT_SIDE",.9,1.1}})
value(asp,-0.36,T1,TS,"F15VSD_TGT_HDG","%03.0f")
local m=node(A,{{"F15VSD_MSL_ON",.5,1.5}})
value(m,0.42,T1,TS,"F15VSD_TTA","%.0f/","RightCenter",{{"F15VSD_TTA_ON",.5,1.5}})
value(m,0.42,T1,TS,"F15VSD_TTI","H%02.0f","LeftCenter")
value(A,0.87,T1,TS,"F15VSD_RNG","%.0f","RightCenter")
-- window 4: target altitude "21-6" with its caret
local a4=node(t,{{"F15VSD_ALT_ON",.5,1.5}})
line(a4,{{-GRID+0.075,0.27,-GRID+0.02,0.235},{-GRID+0.02,0.235,-GRID+0.075,0.20}})
value(a4,-0.635,0.235,TS,"F15VSD_ALT_K","%.0f","RightCenter")
value(a4,-0.635,0.235,TS,"F15VSD_ALT_H","-%.0f","LeftCenter")
-- window 3: ground speed, destination bearing-range, time of flight, TAS
local T3=-0.94
value(A,-0.86,T3,TS,"F15VSD_GS","G %.0f","LeftCenter",{{"F15VSD_GS_ON",.5,1.5}})
local d3=node(A,{{"F15VSD_DST_ON",.5,1.5}})
value(d3,-0.20,T3,TS,"F15VSD_DST_BRG","%03.0f","RightCenter")
value(d3,-0.20,T3,TS,"F15VSD_DST_RNG","-%.0f","LeftCenter")
value(A,0.44,T3,TS,"F15VSD_TOF","%.0fSEC","RightCenter",{{"F15VSD_TOF_ON",.5,1.5}})
value(A,0.87,T3,TS,"F15VSD_TAS","T %.0f","RightCenter",{{"F15VSD_TAS_ON",.5,1.5}})
-- BIT window: bar, mode and PRF ("1HIGH", "2TWSH", "1 MED")
local B=node(R,{{"F15VSD_MODE",.5,9.5}})
local BY,BS=-0.80,0.094
value(B,-0.83,BY,BS,"F15VSD_BAR","%.0f")
local tws=node(B,{{"F15VSD_MODE",1.9,2.1}})
text(tws,-0.79,BY,BS,"TWSH",nil,nil,{{"F15VSD_PRF",.9,1.1}})
text(tws,-0.79,BY,BS,"TWSM",nil,nil,{{"F15VSD_PRF",1.9,2.1}})
text(tws,-0.79,BY,BS,"TWSI",nil,nil,{{"F15VSD_PRF",2.9,3.1}})
local other=node(B,{{"F15VSD_MODE",.5,1.9}})
local other2=node(B,{{"F15VSD_MODE",2.1,9.5}})
for _,o in ipairs({other,other2}) do
    text(o,-0.79,BY,BS,"HIGH",nil,nil,{{"F15VSD_PRF",.9,1.1}})
    text(o,-0.79,BY,BS," MED",nil,nil,{{"F15VSD_PRF",1.9,2.1}})
    text(o,-0.79,BY,BS," ILV",nil,nil,{{"F15VSD_PRF",2.9,3.1}})
end
if log and log.write then
    log.write("F15DL",log.INFO,string.format("VSD v%s built: %d elements, pose %.3f %.3f %.3f pitch %.2f",cfg.version,L.count,geo.x,geo.y,geo.z,geo.pitch))
end
