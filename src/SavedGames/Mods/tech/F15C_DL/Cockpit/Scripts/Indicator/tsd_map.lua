-- TSD map (2.0): the theatre's own raster charts, read from the game folder
-- when the cockpit is built. Nothing of the charts is copied into this mod.
-- Each theatre ships a chart index, Mods/terrains/<theatre>/RasterCharts/
-- rasterCharts.sup5, listing every chart tile with its texture name and its
-- bounds in DCS map coordinates (x north, z east, metres). This page uses
-- the 1:1,000,000 set (64 m per pixel, tiles of 65.5 km; the 1:2M or 1:500k
-- set if a theatre has no 1:1M set).
-- One tile set per range (the scale is fixed per element), all under:
--   window (clips to the glass) -> ownship point (F15DL_OWN_Y) -> rotor
--   (F15DL_MAP_ROT, heading up) -> range node (F15DL_RNG_IDX, moved by
--   F15DL_MAP_X / F15DL_MAP_Y so ownship sits on the rotor origin) -> tiles
-- Brightness: a black veil over the map (F15DL_MAP_BRT 1-4; 5 = none).
-- Where the theatre is looked up: Logs/F15DL_terrain_v1.txt (written by the
-- F15DL_bullseye.lua hook when the mission loads), else the terrain's
-- kneeboard folder, else <game folder>/Mods/terrains/<terrain name>.
return function(L,cfg,geo,options)
local T="F15DL_TSD"
local MAP_LEVEL=7
local function note(message) if log and log.write then log.write("F15DL",log.INFO,"TSD map: "..message) end end
if options.map~=1 then note("off in the options");return {tiles=0,why="OFF"} end
local ok_lfs,lfs=pcall(require,"lfs")
if not ok_lfs or type(lfs)~="table" then note("lfs not available");return {tiles=0,why="NO CHARTS"} end

local function exists(path) return path and lfs.attributes(path,"mode")=="file" end
local function slash(path) path=tostring(path):gsub("\\","/");if path:sub(-1)~="/" then path=path.."/" end;return path end
-- Candidate chart index files, first hit wins.
local candidates={}
do
    local f=io.open(lfs.writedir().."Logs/F15DL_terrain_v1.txt","r")
    if f then
        local tag,theatre,root=f:read("*l"),f:read("*l"),f:read("*l")
        f:close()
        if tag=="F15TER1" and theatre and root then
            candidates[#candidates+1]=slash(root).."Mods/terrains/"..theatre.."/RasterCharts/rasterCharts.sup5"
        end
    end
    if get_terrain_related_data then
        local ok,kb=pcall(get_terrain_related_data,"KNEEBOARD")
        if ok and type(kb)=="string" then candidates[#candidates+1]=slash(kb).."../RasterCharts/rasterCharts.sup5" end
        local ok2,name=pcall(get_terrain_related_data,"name")
        if ok2 and type(name)=="string" then
            candidates[#candidates+1]=slash(lfs.currentdir()).."Mods/terrains/"..name.."/RasterCharts/rasterCharts.sup5"
        end
    end
end
local index_path
for _,path in ipairs(candidates) do if exists(path) then index_path=path;break end end
if not index_path then
    note("no chart index found (tried: "..table.concat(candidates,", ")..")")
    return {tiles=0,why="NO CHARTS"}
end

-- Read the index: "colorTexture" <u32 0> <u32 1> <u32 n> <name> ... "NODEFINITIONS"
-- <i32 -1> <u32> <4x4 float matrix> <bbox: 6 floats min x,y,z max x,y,z>.
local f=io.open(index_path,"rb")
local data=f and f:read("*a")
if f then f:close() end
if type(data)~="string" then note("cannot read "..index_path);return {tiles=0,why="NO CHARTS"} end
local function u32(i) local a,b,c,d=data:byte(i,i+3);return a+b*256+c*65536+d*16777216 end
local function f32(i)
    local b1,b2,b3,b4=data:byte(i,i+3)
    local sign=b4>127 and -1 or 1
    local e=(b4%128)*2+math.floor(b3/128)
    local m=(b3%128)*65536+b2*256+b1
    if e==0 then return sign*m*2^-149 end
    if e==255 then return nil end
    return sign*(1+m/8388608)*2^(e-127)
end
local sets={}
local pos=1
while true do
    local a=data:find("colorTexture",pos,true)
    if not a then break end
    pos=a+12
    local n=u32(a+20)
    if n>0 and n<64 then
        local name=data:sub(a+24,a+23+n)
        local d=data:find("NODEFINITIONS",a+24+n,true)
        if d and d-a<200 then
            local q=d+13+8+64 -- after -1, a 4-byte field and the matrix
            local x0,z0,x1,z1=f32(q),f32(q+8),f32(q+12),f32(q+20)
            local scale=name:match("^(%d+)[mM]")
            if scale and x0 and z0 and x1 and z1 and x1>x0 and z1>z0 then
                local list=sets[scale] or {};sets[scale]=list
                list[#list+1]={name=name,x0=x0,z0=z0,x1=x1,z1=z1}
            end
        end
    end
end
local chosen,tiles
for _,s in ipairs({"64","128","32"}) do if sets[s] and #sets[s]>0 then chosen,tiles=s,sets[s];break end end
if not tiles then note("no 1:1M / 1:2M / 1:500k tiles in "..index_path);return {tiles=0,why="NO CHARTS"} end
note(string.format("%d tiles of the %s m/pixel set from %s",#tiles,chosen,index_path))

-- Elements. Coordinates in metres on the display plane (SetScale METERS).
local hw,hh=geo.width/2,geo.height/2
local function clip(e,relation)
    e.h_clip_relation=relation or h_clip_relations.COMPARE
    e.level=MAP_LEVEL
    e.collimated=false
end
local p,c=L.gate({{"F15DL_MAP_ON",.5,1.5},{"F15DL_MAP_POS",.5,1.5}})
local window=CreateElement "ceMeshPoly"
window.name="F15DL_MAP_WINDOW";window.parent_element=T
window.primitivetype="triangles";window.vertices={{-hw,hh},{hw,hh},{hw,-hh},{-hw,-hh}};window.indices={0,1,2,0,2,3}
window.material=L.mat({255,255,255,255});window.blend_mode=blend_mode.IBM_NO_WRITECOLOR;window.change_opacity=false
window.element_params=p;window.controllers=c
clip(window,h_clip_relations.REWRITE_LEVEL)
Add(window);L.count=L.count+1
local function node(name,parent,params,controllers)
    local e=CreateElement "ceSimple"
    e.name=name;e.parent_element=parent
    if params then e.element_params=params;e.controllers=controllers end
    clip(e);Add(e);L.count=L.count+1
    return name
end
local own=node("F15DL_MAP_OWN","F15DL_MAP_WINDOW",{"F15DL_OWN_Y"},{{"move_up_down_using_parameter",0,L.half}})
local rotor=node("F15DL_MAP_ROTOR",own,{"F15DL_MAP_ROT"},{{"rotate_using_parameter",0,1}})
local white=MakeMaterial(nil,{255,255,255,255})
local materials={}
for i,range in ipairs(cfg.ranges) do
    local k=cfg.compass/(range*1852) -- display units per metre
    local m=k*L.half                  -- display metres per map metre
    local r=node("F15DL_MAP_R"..i,rotor,{"F15DL_RNG_IDX","F15DL_MAP_X","F15DL_MAP_Y"},
        {{"parameter_in_range",0,i-.1,i+.1},{"move_left_right_using_parameter",1,L.half},{"move_up_down_using_parameter",2,L.half}})
    for j,t in ipairs(tiles) do
        local e=CreateElement "ceTexPoly"
        e.name="F15DL_MAP_"..i.."_"..j;e.parent_element=r
        -- north up: screen x = map z (east), screen y = map x (north)
        e.vertices={{t.z0*m,t.x1*m},{t.z1*m,t.x1*m},{t.z1*m,t.x0*m},{t.z0*m,t.x0*m}}
        e.indices={0,1,2,0,2,3}
        e.tex_coords={{0,0},{1,0},{1,1},{0,1}}
        local mat=materials[t.name]
        if not mat then mat=MakeMaterial(t.name,{255,255,255,255});materials[t.name]=mat end
        e.material=mat
        e.use_mipfilter=true
        clip(e);Add(e);L.count=L.count+1
    end
end
-- Brightness: a black veil over the map. F15DL_MAP_BRT 1-5 = map at 25, 40
-- (default), 60, 80 and 100 per cent, so the symbols stay readable over the
-- pale chart colours.
for b,alpha in ipairs({191,153,102,51}) do
    local e=CreateElement "ceMeshPoly"
    e.name="F15DL_MAP_VEIL"..b;e.parent_element="F15DL_MAP_WINDOW"
    e.primitivetype="triangles";e.vertices={{-hw,hh},{hw,hh},{hw,-hh},{-hw,-hh}};e.indices={0,1,2,0,2,3}
    e.material=L.mat({0,0,0,alpha})
    e.element_params={"F15DL_MAP_BRT"};e.controllers={{"parameter_in_range",0,b-.1,b+.1}}
    clip(e);Add(e);L.count=L.count+1
end
return {tiles=#tiles,elements=#tiles*#cfg.ranges,scale=chosen,path=index_path,level=MAP_LEVEL,white=white}
end
