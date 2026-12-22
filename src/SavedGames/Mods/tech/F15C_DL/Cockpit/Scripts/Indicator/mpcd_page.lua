dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(METERS)
local base=LockOn_Options.script_path
local cfg=dofile(base.."config.lua")
-- Base pose from the cockpit model, optional geometry_user.lua, and the SIZE
-- saved by the CAL page (Saved Games/DCS/Config/F15C_DL_calibration.lua).
local geo=dofile(base.."geometry.lua")(base,base.."../../../../../Config/F15C_DL_calibration.lua")
local L=dofile(base.."Indicator/lib.lua")
L.setup(geo)
-- text scale (config pacs_text; geometry_user.lua pacs_text overrides it)
do
    local ts=cfg.pacs_text or 1
    local ok,user=pcall(dofile,base.."../../geometry_user.lua")
    if ok and type(user)=="table" and type(user.pacs_text)=="number" and user.pacs_text>=0.8 and user.pacs_text<=2.0 then ts=user.pacs_text end
    L.TS=ts
    L.TS_SIDE=math.min(ts,cfg.pacs_text_side or ts)
    cfg.ts=ts
end

local function simple(name,parent,pos,rot,params,controllers)
    local e=CreateElement "ceSimple"
    e.name=name;e.parent_element=parent;e.collimated=false
    if pos then e.init_pos=pos end
    if rot then e.init_rot=rot end
    if params then e.element_params=params end
    if controllers then e.controllers=controllers end
    Add(e);L.count=L.count+1
    return name
end
-- Pose chain: cockpit origin -> base pose -> live calibration offsets.
-- Live pitch/yaw/depth use a fixed 90 degree frame turn, the proven in-plane
-- rotate/move controller, and the inverse turn, so at zero they are identity.
local root=CreateElement "ceSimple"
root.name="F15DL_ORIGIN";root.collimated=false
root.controllers={{"set_origin_to_cockpit_shape"}}
Add(root)
simple("F15DL_ANCHOR","F15DL_ORIGIN",{geo.x,geo.y,geo.z},{geo.roll,geo.yaw,geo.pitch})
simple("F15DL_CAL_XY","F15DL_ANCHOR",nil,nil,{"F15DL_CAL_DX","F15DL_CAL_DY"},
    {{"move_left_right_using_parameter",0,1},{"move_up_down_using_parameter",1,1}})
simple("F15DL_CAL_ROLL","F15DL_CAL_XY",nil,nil,{"F15DL_CAL_ROLL"},{{"rotate_using_parameter",0,math.pi/180}})
simple("F15DL_CAL_PA","F15DL_CAL_ROLL",nil,{0,90,0})
simple("F15DL_CAL_P","F15DL_CAL_PA",nil,nil,{"F15DL_CAL_PITCH"},{{"rotate_using_parameter",0,math.pi/180}})
simple("F15DL_CAL_PB","F15DL_CAL_P",nil,{0,-90,0})
simple("F15DL_CAL_YA","F15DL_CAL_PB",nil,{0,0,-90})
simple("F15DL_CAL_Y","F15DL_CAL_YA",nil,nil,{"F15DL_CAL_YAW"},{{"rotate_using_parameter",0,math.pi/180}})
simple("F15DL_CAL_YB","F15DL_CAL_Y",nil,{0,0,90})
simple("F15DL_CAL_ZA","F15DL_CAL_YB",nil,{0,0,90})
simple("F15DL_CAL_Z","F15DL_CAL_ZA",nil,nil,{"F15DL_CAL_DZ"},{{"move_up_down_using_parameter",0,1}})
simple("F15DL_CAL_ZB","F15DL_CAL_Z",nil,{0,0,-90})
simple("F15DL_PLANE","F15DL_CAL_ZB",{0,0,0})

-- Backgrounds first: opaque on SIT/DIAG, see-through on the CAL page. They
-- reach BG_MARGIN beyond the page on every side: the bezel in front hides
-- that part, and no strip of glass shows when the head moves.
local BG_MARGIN=0.008
local hw,hh=geo.width/2+BG_MARGIN,geo.height/2+BG_MARGIN
local quad={{-hw,hh},{hw,hh},{hw,-hh},{-hw,-hh}}
local p,c=L.gate({{"F15DL_VIS",.5,1.5},{"F15DL_PAGE",-.1,1.1}})
L.mesh("F15DL_BACKGROUND","F15DL_PLANE",quad,{0,1,2,0,2,3},L.BG,p,c,true)
p,c=L.gate({{"F15DL_VIS",.5,1.5},{"F15DL_PAGE",1.9,2.1}})
L.mesh("F15DL_BACKGROUND_CAL","F15DL_PLANE",quad,{0,1,2,0,2,3},{0,0,0,120},p,c,true)

-- Page roots: everything below inherits the visibility gate.
-- PAGE 1 carries the formats (2.0): FMT 1 ARMT, 2 SIT, 3 TSD. SIT and TSD
-- share the symbol layers (F15DL_SIT); SIT-only parts hang under
-- F15DL_SITONLY, the map and the TSD frame under F15DL_TSD. The format row
-- (F15DL_MENU) shows on every page but CAL.
p,c=L.gate({{"F15DL_VIS",.5,1.5},{"F15DL_PAGE",.9,1.1},{"F15DL_FMT",1.9,3.1}})
L.node("F15DL_SIT","F15DL_PLANE",{0,0},p,c)
p,c=L.gate({{"F15DL_FMT",1.9,2.1}})
L.node("F15DL_SITONLY","F15DL_SIT",{0,0},p,c)
p,c=L.gate({{"F15DL_FMT",2.9,3.1}})
L.node("F15DL_TSD","F15DL_SIT",{0,0},p,c)
p,c=L.gate({{"F15DL_VIS",.5,1.5},{"F15DL_PAGE",.9,1.1},{"F15DL_FMT",.9,1.1}})
L.node("F15DL_ARMT","F15DL_PLANE",{0,0},p,c)
p,c=L.gate({{"F15DL_VIS",.5,1.5},{"F15DL_PAGE",-.1,1.1}})
L.node("F15DL_MENU","F15DL_PLANE",{0,0},p,c)
p,c=L.gate({{"F15DL_VIS",.5,1.5},{"F15DL_PAGE",-.1,.1}})
L.node("F15DL_DIAG","F15DL_PLANE",{0,0},p,c)
p,c=L.gate({{"F15DL_VIS",.5,1.5},{"F15DL_PAGE",1.9,2.1}})
L.node("F15DL_CAL","F15DL_PLANE",{0,0},p,c)

local function build(file,...) return dofile(base.."Indicator/"..file)(L,cfg,...) end
-- Draw order: the map first (under every symbol), the shared SIT layers,
-- then the frames and legends.
local options=dofile(base.."options.lua")()
-- The map must never cost the rest of the page: any error leaves it empty.
local ok_map,map=pcall(build,"tsd_map.lua",geo,options)
if not ok_map or type(map)~="table" then
    if log and log.write then log.write("F15DL",log.ERROR,"TSD map not built: "..tostring(map)) end
    map={tiles=0,why="ERROR"}
end
build("sit_static.lua")
build("sit_threats.lua",dofile(base.."../../threat_labels.lua"))
build("sit_lines.lua")
build("sit_route.lua")
build("sit_tracks.lua")
build("sit_cursor.lua")
build("tsd_frame.lua",map)
build("sit_text.lua",dofile(base.."../../target_type.lua"))
build("armt_page.lua")
build("pacs_menu.lua")
-- the DIAG and CAL pages (set-up screens with long rows) keep the base size
L.TS,L.TS_SIDE=1,1
build("page_diag.lua")
build("page_cal.lua",geo)
L.TS,L.TS_SIDE=cfg.ts,math.min(cfg.ts,cfg.pacs_text_side or cfg.ts)
if log and log.write then
    log.write("F15DL",log.INFO,string.format("MPCD overlay v%s built: %d elements (%d map tiles), pose %.3f %.3f %.3f size %.3fx%.3f, text x%.2f",
        cfg.version,L.count,map.tiles,geo.x,geo.y,geo.z,geo.width,geo.height,cfg.ts))
end
