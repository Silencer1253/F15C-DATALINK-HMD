-- VSD datalink layer (2.0, option 1): the datalink picture in the F-15E style
-- over FC3's own VSD - friendly circle (green), hostile triangle (red),
-- unknown square (yellow); dashed until locked, solid when locked, a star for
-- the primary target; altitude in thousands above, heading tick, and the
-- primary target's type name below. FC3 draws everything else (radar
-- contacts, launch zone, times of flight, target data).
-- Placement: on FC3's own radar picture, the plane FC3 draws its VSD on (the
-- RADAR-PLASHKA connectors of the FC3 cockpit model: centre at model x 0.7496
-- forward, y -0.3468, z -0.1446, a vertical plane), 0.6 mm in front of it.
-- The pose is set from those numbers on the cockpit-shape origin, as for the
-- VSD housing: indicator connectors are looked up in the main panel model,
-- which is the plugin's own (it has TEWS-PLASHKA, not RADAR-PLASHKA), and the
-- first test build that named them drew the layer at the HUD.
-- Coordinates: metres on that plane. FC3's B-scope box is +-BOX m about the
-- centre (0.892 of the 0.0458 m half width, measured on FC3's 2D radar
-- picture and the stock cockpit); the layer's contact positions (display
-- units, box half = GRID) are scaled onto it.
-- Optional in Saved Games/DCS/Mods/tech/F15C_DL/geometry_user.lua:
-- vsd_dl_x, vsd_dl_y (metres, added; right / up), vsd_dl_scale (factor), and
-- vsd_dl_frame = true for a thin magenta outline of the box assumed here
-- (to line it up with FC3's grid).
-- Stencil: level 6 inside the box (rewritten, then cleared).
dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(METERS)
local base=LockOn_Options.script_path
local cfg=dofile(base.."config.lua")
local GRID=0.875
local BOX=0.0408
local FC3_X,FC3_Y,FC3_Z=0.7496,-0.3468,-0.1446   -- model x forward, y up, z right (m)
local FRONT=0.0006
local dx,dy,k,frame=0,0,1,false
do
    local ok,user=pcall(dofile,base.."../../geometry_user.lua")
    if ok and type(user)=="table" then
        local function num(v,lim) return type(v)=="number" and v==v and math.abs(v)<lim and v or nil end
        dx=num(user.vsd_dl_x,0.02) or 0;dy=num(user.vsd_dl_y,0.02) or 0
        local s=num(user.vsd_dl_scale,2);if s and s>0.7 and s<1.3 then k=s end
        frame=user.vsd_dl_frame==true
    end
end
local L=dofile(base.."Indicator/lib.lua")
L.setup({width=2*BOX*k/GRID,height=2*BOX*k/GRID})     -- 1 DU = BOX/GRID metres
local type_info=dofile(base.."../../target_type.lua")
local G={70,255,100,255}
local DL={{80,235,95,255},{255,64,52,255},{255,226,48,255}} -- friendly, hostile, unknown
local W=0.0085
L.CHAR_W=0.27
local n=0
local function name(s) n=n+1;return "F15VDL_"..s.."_"..n end
local function line(parent,segs,color,width,params,controllers)
    local w=(width or W)*L.half
    L.line(name("L"),parent,segs,color or G,params,controllers,{width=w,halo=w*2.2,halo_alpha=40})
end
local function value(parent,x,y,size,param,format,align,gates,color)
    L.value_text(name("V"),parent,x,y,size,color or G,align or "LeftCenter",format,param,gates or {},L.PASSES_LIGHT)
end
local function node(parent,gates,pos)
    local p,c=L.gate(gates)
    return L.node(name("N"),parent,pos or {0,0},p,c)
end
local function mover(parent,xp,yp,gates) return L.mover(name("M"),parent,xp,yp,gates) end

-- pose chain: cockpit-shape origin, the plane (indicator x right = model z,
-- y up, z forward = model x), then the layer
local origin=CreateElement "ceSimple"
origin.name="F15VDL_ORIGIN";origin.collimated=false
origin.controllers={{"set_origin_to_cockpit_shape"}}
Add(origin);L.count=L.count+1
local anchor=CreateElement "ceSimple"
anchor.name="F15VDL_ANCHOR";anchor.parent_element="F15VDL_ORIGIN";anchor.collimated=false
anchor.init_pos={FC3_Z+dx,FC3_Y+dy,FC3_X-FRONT};anchor.init_rot={0,0,0}
Add(anchor);L.count=L.count+1
local root=CreateElement "ceSimple"
root.name="F15VDL_ROOT";root.parent_element="F15VDL_ANCHOR";root.collimated=false
Add(root);L.count=L.count+1
local A=L.node("F15VDL","F15VDL_ROOT",{0,0},L.gate({{"F15VSD_ON",.5,1.5}}))
local hb=L.m(GRID+0.004)
local box={{-hb,hb},{hb,hb},{hb,-hb},{-hb,-hb}}
if frame then
    line("F15VDL_ROOT",L.box(0,0,GRID,GRID),{255,0,255,255},0.006)
    line("F15VDL_ROOT",{{-0.06,0,0.06,0},{0,-0.06,0,0.06}},{255,0,255,255},0.006)
end
L.stencil("F15VDL_BOX_MASK",A,box,{0,1,2,0,2,3},h_clip_relations.REWRITE_LEVEL,6)
L.clip=6

local function star(r)
    local p={}
    for i=0,9 do local a=math.pi*i/5;local rr=i%2==0 and r or r*0.42;p[#p+1]={rr*math.sin(a),rr*math.cos(a)} end
    return p
end
for i=1,cfg.vsd_slots do
    local s="F15VSD_C"..i.."_"
    local c=mover(A,s.."X",s.."Y",{{s.."ON",.5,1.5},{s.."DL",.5,3.5}})
    for kk=1,3 do
        local col=DL[kk]
        local dn=node(c,{{s.."DL",kk-.1,kk+.1}})
        local shape=node(dn,{{s.."STAR",-.1,.1}})
        local solid=node(shape,{{s.."DASH",-.1,.1}})
        local dashed=node(shape,{{s.."DASH",.9,1.1}})
        if kk==1 then
            line(solid,L.circle(0,0,0.052,24),col)
            line(dashed,L.dotted_circle(0,0,0.052,8),col)
        elseif kk==2 then
            local tri={{0,0.062},{0.056,-0.034},{-0.056,-0.034}}
            line(solid,L.polygon(tri),col)
            line(dashed,L.dotted_polygon(tri,2),col)
        else
            local sq={{-0.045,0.045},{0.045,0.045},{0.045,-0.045},{-0.045,-0.045}}
            line(solid,L.polygon(sq),col)
            line(dashed,L.dotted_polygon(sq,2),col)
        end
        line(node(dn,{{s.."STAR",.9,1.1}}),L.polygon(star(0.062)),col,0.010)
        local dr=L.node(name("DR"),dn,{0,0},{s.."ROT"},{{"rotate_using_parameter",0,1}})
        line(dr,{{0,0.062,0,0.12}},col)
        value(dn,0,0.11,0.078,s.."ALT","%.0f","CenterCenter",{{s.."ALTON",.5,1.5}},col)
    end
end
-- aircraft type under the primary target (the status layer's type-name codes)
local id=mover(A,"F15VSD_ID_X","F15VSD_ID_Y",{{"F15VSD_ID_ON",.5,1.5},{"F15DL_TYPE_ON",.5,1.5}})
local PITCH,SIZE=0.046,0.070
local idc=L.node("F15VDL_ID_C",id,{0,0},{"F15DL_TYPE_X"},{{"move_left_right_using_parameter",0,0.5*PITCH/cfg.type_pitch*L.half}})
for slot=1,cfg.type_length do
    for kk=1,#type_info.alphabet do
        local ch=type_info.alphabet:sub(kk,kk);local b=ch:byte()
        local p,c=L.gate({{"F15DL_TYPE_C"..slot,b-.1,b+.1}})
        L.text(name("ID"),idc,(slot-0.5)*PITCH,0,SIZE,G,"CenterCenter",ch,nil,p,c,L.PASS_ONE)
    end
end
L.clip=nil
L.stencil("F15VDL_BOX_CLEAR",A,box,{0,1,2,0,2,3},h_clip_relations.REWRITE_LEVEL,0)
if log and log.write then
    log.write("F15DL",log.INFO,string.format("VSD datalink layer v%s built: %d elements, pose %.4f %.4f %.4f, box %.4f m, offset %.4f %.4f, frame %s",
        cfg.version,L.count,FC3_Z+dx,FC3_Y+dy,FC3_X-FRONT,BOX*k,dx,dy,tostring(frame)))
end
