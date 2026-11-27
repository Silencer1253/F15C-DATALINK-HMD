-- F-15C DL cockpit device (avLuaDevice, id 110). Reads the export data file
-- (Logs/F15DL_data_v2.txt, 10 Hz), projects it into display units and drives
-- the MPCD overlay parameters. Parameters are only written when their value
-- changes, and the page is only re-projected when new data or a new view
-- setting arrives.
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
local calibration_path=lfs.writedir().."Config/F15C_DL_calibration.lua"
local geo,base_w,base_h=dofile(scripts.."geometry.lua")(scripts,calibration_path)
local calibration=dofile(scripts.."Systems/calibration.lua")(cfg,P,calibration_path,
    {base_w=base_w,base_h=base_h,built_w=geo.width,built_h=geo.height})

local CMD={TOGGLE=32400,PAGE=32401,RANGE_CYCLE=32402,RANGE_UP=32403,RANGE_DOWN=32404,
    CAL_MODE=32405,CAL_ITEM=32406,CAL_LEFT=32407,CAL_RIGHT=32408,CAL_UP=32409,CAL_DOWN=32410,
    CAL_SAVE=32411,CAL_RESET=32412,THREATS=32413,CENTER=32414,
    CAL_LEFT_HOLD=32417,CAL_RIGHT_HOLD=32418,CAL_UP_HOLD=32419,CAL_DOWN_HOLD=32420}
-- CAL arrows: 'down' = one step, 'pressed' (held) = repeat. Key-up is not used.
local CAL_STEP={[CMD.CAL_LEFT]=1,[CMD.CAL_RIGHT]=2,[CMD.CAL_UP]=3,[CMD.CAL_DOWN]=4}
local CAL_HOLD={[CMD.CAL_LEFT_HOLD]=1,[CMD.CAL_RIGHT_HOLD]=2,[CMD.CAL_UP_HOLD]=3,[CMD.CAL_DOWN_HOLD]=4}

local visible,page=P("VIS"),P("PAGE")
local heading,own_ok=P("HDG"),P("OWN_OK")
local range_param,own_y,decenter_param,threat_param,one=P("RNG"),P("OWN_Y"),P("DCTR"),P("THRT"),P("ONE")
local manual_visible,sit_page,range_index,decentered,threats_on=1,1,cfg.default_range,true,true
local sensors,counter,last_good=nil,0,nil
local view_key,perf_t,perf_max,perf_n,perf_next=nil,0,0,0,nil
local last_file_stamp=nil

local function refresh()
    local cal=calibration.is_active()
    visible:set((manual_visible==1 or cal) and 1 or 0)
    page:set(cal and 2 or sit_page)
    range_param:set(cfg.ranges[range_index])
    own_y:set(decentered and -cfg.decenter or 0)
    decenter_param:set(decentered and 1 or 0)
    threat_param:set(threats_on and 1 or 0)
end
local function acquire()
    local ok,value=pcall(get_base_data)
    sensors=ok and value or nil
end
local function read(method)
    if not sensors then return nil end
    local ok,value=pcall(function() return sensors[method](sensors) end)
    if ok and type(value)=="number" and value==value and math.abs(value)<1e9 then return value end
    return nil
end

make_default_activity(0.05)
function post_initialize()
    counter=0;last_good=nil;manual_visible=1;sit_page=1;view_key=nil;perf_next=nil;last_file_stamp=nil
    range_index=cfg.default_range;decentered=true;threats_on=true
    tracks.initialize();radar.initialize();status.initialize();threats.initialize();calibration.initialize()
    heading:set(0);own_ok:set(0);one:set(1)
    refresh()
    acquire()
    for _,command in pairs(CMD) do dev:listen_command(command) end
    record(string.format("device initialized v%s; F-15C only; device=110 commands=32400-32414,32417-32420; screen %.4fx%.4f m (base %.4fx%.4f)",
        cfg.version,geo.width,geo.height,base_w,base_h))
end

function SetCommand(command,value)
    if value<=0.5 then return end -- release events carry nothing this device needs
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
local function view_signature() return range_index*4+(decentered and 2 or 0)+(threats_on and 1 or 0) end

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
        local view=G.view(range,decentered)
        threats.project(view,threats_on)
        status.project(view)
        radar.project(view,range)
        tracks.project(view)
    end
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
