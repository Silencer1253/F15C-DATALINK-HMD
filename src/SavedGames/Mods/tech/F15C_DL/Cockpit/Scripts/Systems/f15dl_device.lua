-- F-15C DL cockpit device (avLuaDevice, id 110). Reads the export data file
-- (Logs/F15DL_data_v2.txt, 10 Hz), projects it into display units and drives
-- the MPCD (PACS) parameters. Parameters are only written when their value
-- changes, and the page is only re-projected when new data or a new view
-- setting arrives.
-- 2.0: three formats on the PACS, picked with the bottom-row buttons or binds:
-- ARMT (stores), SIT (as before) and TSD (SIT symbols over the theatre's
-- raster charts, heading up). PACS buttons (clickable, F-15E numbering):
--   PB 6 ARMT  PB 7 SIT  PB 8 TSD            (SIT, TSD)
--   PB 10 SIT  PB 8 TSD                       (ARMT)
--   PB 1 THRT  PB 2 DCTR/CNTR                (SIT, TSD)
--   PB 3 DIAG (SIT) / MAP on-off (TSD)       PB 4 map brightness 1-5 (TSD)
--   PB 15 range up  PB 14 range down         (SIT, TSD)
local dev=GetSelf()
local lfs=require("lfs")
local root=lfs.writedir().."Mods/tech/F15C_DL/"
local scripts=root.."Cockpit/Scripts/"
local cfg=dofile(scripts.."config.lua")
local writes=0
-- Parameter handle that skips writes of an unchanged value.
local function P(name)
    local h=get_param_handle("F15DL_"..name)
    local last
    return {set=function(_,v) if v~=last then last=v;writes=writes+1;h:set(v) end end,
        get=function() return h:get() end}
end
local data_path=lfs.writedir().."Logs/F15DL_data_v2.txt"
local clock=(os and os.clock) or function() return 0 end
local function record(message) if log and log.write then log.write("F15DL",log.INFO,message) end end

local G=dofile(scripts.."Systems/plot.lua")(cfg)
local tracks=dofile(scripts.."Systems/tracks_layer.lua")(cfg,P,G)
local radar=dofile(scripts.."Systems/radar_layer.lua")(cfg,P,G)
local status=dofile(scripts.."Systems/status_layer.lua")(cfg,P,G,dofile(root.."target_type.lua"))
local threats=dofile(scripts.."Systems/threats_layer.lua")(cfg,P,G)
local map=dofile(scripts.."Systems/map_layer.lua")(cfg,P)
local stores=dofile(scripts.."Systems/stores_layer.lua")(cfg,P)
local options=dofile(scripts.."options.lua")()
local read -- cockpit data reader (defined below); the VSD layer calls it
local vsd=(options.vsd==1 or options.vsd==2) and dofile(scripts.."Systems/vsd_layer.lua")(cfg,function(m) return read(m) end) or nil
local calibration_path=lfs.writedir().."Config/F15C_DL_calibration.lua"
local geo,base_w,base_h=dofile(scripts.."geometry.lua")(scripts,calibration_path)
local calibration=dofile(scripts.."Systems/calibration.lua")(cfg,P,calibration_path,
    {base_w=base_w,base_h=base_h,built_w=geo.width,built_h=geo.height})

local CMD=dofile(scripts.."commands.lua")
local LISTEN={}
for name,command in pairs(CMD) do if name~="PB" and name~="RB" and not name:match("^IEWS") then LISTEN[#LISTEN+1]=command end end
for n=1,20 do LISTEN[#LISTEN+1]=CMD.PB+n end
local ARMT,SIT,TSD=1,2,3
-- CAL arrows: 'down' = one step, 'pressed' (held) = repeat. Key-up is not used.
local CAL_STEP={[CMD.CAL_LEFT]=1,[CMD.CAL_RIGHT]=2,[CMD.CAL_UP]=3,[CMD.CAL_DOWN]=4}
local CAL_HOLD={[CMD.CAL_LEFT_HOLD]=1,[CMD.CAL_RIGHT_HOLD]=2,[CMD.CAL_UP_HOLD]=3,[CMD.CAL_DOWN_HOLD]=4}

local visible,page=P("VIS"),P("PAGE")
local heading,own_ok=P("HDG"),P("OWN_OK")
local range_param,own_y,decenter_param,threat_param,one=P("RNG"),P("OWN_Y"),P("DCTR"),P("THRT"),P("ONE")
local fmt_param,range_idx_param,map_on_param,map_brt_param=P("FMT"),P("RNG_IDX"),P("MAP_ON"),P("MAP_BRT")
local manual_visible,sit_page,range_index,decentered,threats_on=1,1,cfg.default_range,true,true
local fmt,map_on,map_brt=SIT,options.map==1,2
local sensors,counter,last_good=nil,0,nil
local view_key,perf_t,perf_max,perf_n,perf_next=nil,0,0,0,nil
local last_file_stamp=nil

local function refresh()
    local cal=calibration.is_active()
    visible:set((manual_visible==1 or cal) and 1 or 0)
    page:set(cal and 2 or (fmt==SIT and sit_page or 1))
    fmt_param:set(fmt)
    range_idx_param:set(range_index)
    map_on_param:set(map_on and 1 or 0)
    map_brt_param:set(map_brt)
    range_param:set(cfg.ranges[range_index])
    own_y:set(decentered and -cfg.decenter or 0)
    decenter_param:set(decentered and 1 or 0)
    threat_param:set(threats_on and 1 or 0)
end
local function acquire()
    local ok,value=pcall(get_base_data)
    sensors=ok and value or nil
end
function read(method)
    if not sensors then return nil end
    local ok,value=pcall(function() return sensors[method](sensors) end)
    if ok and type(value)=="number" and value==value and math.abs(value)<1e9 then return value end
    return nil
end

make_default_activity(0.05)
function post_initialize()
    counter=0;last_good=nil;manual_visible=1;sit_page=1;view_key=nil;perf_next=nil;last_file_stamp=nil
    range_index=cfg.default_range;decentered=true;threats_on=true
    fmt,map_on,map_brt=SIT,options.map==1,2
    tracks.initialize();radar.initialize();status.initialize();threats.initialize();calibration.initialize()
    map.initialize();stores.initialize()
    if vsd then vsd.initialize() end
    heading:set(0);own_ok:set(0);one:set(1)
    refresh()
    acquire()
    for _,command in ipairs(LISTEN) do dev:listen_command(command) end
    record(string.format("device initialized v%s; F-15C only; device=110 commands=32400-32414,32417-32427,32450-32469; screen %.4fx%.4f m (base %.4fx%.4f); TSD map option %d; VSD %s",
        cfg.version,geo.width,geo.height,base_w,base_h,options.map,vsd and (options.vsd==1 and "FC3 picture + datalink layer" or "plugin display") or "off (option)"))
end

-- PACS push button n (1-20) on the current format.
local function pacs_button(n)
    if fmt==ARMT then
        -- the FC3 page's legends: SIT on PB 10 (PB 6 MODE and PB 7 S do
        -- nothing, as in FC3); PB 8, unlabelled there, still opens TSD
        if n==10 then fmt=SIT;return true
        elseif n==8 then fmt=TSD;return true end
        return false
    end
    if n==6 then fmt=ARMT;return true
    elseif n==7 then fmt=SIT;return true
    elseif n==8 then fmt=TSD;return true end
    if n==1 then threats_on=not threats_on
    elseif n==2 then decentered=not decentered
    elseif n==15 then range_index=math.min(#cfg.ranges,range_index+1)
    elseif n==14 then range_index=math.max(1,range_index-1)
    elseif n==3 and fmt==SIT then sit_page=sit_page==1 and 0 or 1
    elseif n==3 and fmt==TSD then map_on=not map_on
    elseif n==4 and fmt==TSD then map_brt=map_brt%5+1
    else return false end
    return true
end

function SetCommand(command,value)
    if value<=0.5 then return end -- release events carry nothing this device needs
    if command>CMD.PB and command<=CMD.PB+20 then
        local n=command-CMD.PB
        if not calibration.is_active() and manual_visible==1 then pacs_button(n) end
        refresh();return
    end
    local direction=CAL_STEP[command]
    if direction then calibration.key_down(direction);return end
    direction=CAL_HOLD[command]
    if direction then calibration.key_held(direction);return end
    if command==CMD.TOGGLE then
        manual_visible=manual_visible==1 and 0 or 1
        record("SIT overlay visible="..manual_visible)
    elseif command==CMD.PAGE then
        sit_page=sit_page==1 and 0 or 1
    elseif command==CMD.RANGE_CYCLE then
        range_index=range_index%#cfg.ranges+1
    elseif command==CMD.RANGE_UP then
        range_index=math.min(#cfg.ranges,range_index+1)
    elseif command==CMD.RANGE_DOWN then
        range_index=math.max(1,range_index-1)
    elseif command==CMD.THREATS then
        threats_on=not threats_on
    elseif command==CMD.CENTER then
        decentered=not decentered
    elseif command==CMD.FMT_ARMT then fmt=ARMT
    elseif command==CMD.FMT_SIT then fmt=SIT
    elseif command==CMD.FMT_TSD then fmt=TSD
    elseif command==CMD.FMT_NEXT then fmt=fmt%3+1
    elseif command==CMD.MAP then map_on=not map_on
    elseif command==CMD.MAP_BRT then map_brt=map_brt%5+1
    elseif command==CMD.CAL_MODE then
        calibration.set_active(not calibration.is_active())
        record("calibration mode="..tostring(calibration.is_active()))
    elseif command==CMD.CAL_ITEM then
        if calibration.is_active() then calibration.next_item() end
    elseif command==CMD.CAL_SAVE then
        if calibration.is_active() then calibration.save() end
    elseif command==CMD.CAL_RESET then
        if calibration.is_active() then calibration.reset() end
    end
    refresh()
end

-- One read of the data file; returns its sections or nil when the file is
-- missing or caught half-written (then every layer keeps its last values).
local function read_sections()
    local file=io.open(data_path,"r")
    if not file then return nil end
    local text=file:read("*a");file:close()
    if type(text)~="string" then return nil end
    local stamp=text:match("^F15DL2 ([%d%.]+)\n")
    local cut=text:find("F15DL2END ",1,true)
    if not stamp or not cut or text:sub(cut):match("^F15DL2END ([%d%.]+)")~=stamp then return nil end
    -- Same export cycle as last time: nothing new to parse (the layers age it).
    if stamp==last_file_stamp then return nil end
    last_file_stamp=stamp
    local sections={}
    for key,body in text:sub(1,cut-1):gmatch("@(%u)\n([^@]*)") do sections[key]=body end
    return sections
end
local function view_signature() return fmt*1000+range_index*4+(decentered and 2 or 0)+(threats_on and 1 or 0) end

function update()
    local c0=clock()
    counter=counter+1
    local fresh=false
    if counter%2==0 then
        local sections=read_sections()
        radar.read(0.1,sections and sections.R)
        status.read(0.1,sections and sections.S)
        tracks.read(0.1,sections and sections.T)
        threats.read(0.1,sections and sections.H)
        stores.read(0.1,sections and sections.A)
        map.read(0.1,sections and sections.P,read("getHeading"))
        if vsd then vsd.read(0.1,sections) end
        fresh=true
    end
    if counter%20==1 then acquire() end
    local h=read("getMagneticHeading") or read("getHeading")
    local good=h~=nil
    own_ok:set(good and 1 or 0)
    if good then heading:set(math.deg(h)%360) end
    if good~=last_good then record("own heading valid="..tostring(good));last_good=good end
    local key=view_signature()
    if fresh or key~=view_key then
        view_key=key
        local range=cfg.ranges[range_index]
        local view=fmt==TSD and G.view_tsd(range,decentered) or G.view(range,decentered)
        threats.project(view,threats_on)
        status.project(view)
        radar.project(view,range)
        tracks.project(view)
    end
    if fmt==TSD then map.project(cfg.compass/(cfg.ranges[range_index]*1852),read("getHeading")) end
    if vsd then vsd.update(0.05,tracks.rows()) end
    calibration.tick(0.05)
    -- Load statistics to dcs.log once a minute.
    local spent=(clock()-c0)*1000
    perf_t,perf_n=perf_t+spent,perf_n+1
    if spent>perf_max then perf_max=spent end
    perf_next=perf_next or counter+1200
    if counter>=perf_next then
        record(string.format("perf: cockpit %.2f ms per second (avg %.3f ms per update, max %.1f ms), %d parameter writes per second",
            perf_t/60,perf_t/perf_n,perf_max,math.floor(writes/60+.5)))
        perf_t,perf_n,perf_max,writes,perf_next=0,0,0,0,counter+1200
    end
end
need_to_be_closed=false
