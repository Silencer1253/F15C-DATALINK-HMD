-- F-15C DL right display device (avLuaDevice, id 112, 2.0). Only loaded with
-- the IEWS display option. Three pages on the F-15J IEWS panel (by Misuta-T),
-- all in the F-15E style:
--   RWR  threats from section W of the data file (TEWS page); ECM status
--        (on / off / failed) from the same line
--   ADI  heading tape, attitude ball, CAS, AOA (cockpit units), altitude,
--        vertical velocity, turn and slip, steering to the steerpoint
--   ENG  RPM, temperature, fuel flow, nozzle, oil; cruise data
-- Display buttons (clickable, IEWS numbering): 8 RWR, 7 ADI, 9 ENG. Binds:
-- RWR, ADI, ENG, next page. Parameters F15IW_*, numbers only (DCS turns
-- numeric strings into numbers; a string format on a number crashes).
local dev=GetSelf()
local lfs=require("lfs")
local root=lfs.writedir().."Mods/tech/F15C_DL/"
local scripts=root.."Cockpit/Scripts/"
local CMD=dofile(scripts.."commands.lua")
local data_path=lfs.writedir().."Logs/F15DL_data_v2.txt"
local function record(message) if log and log.write then log.write("F15DL",log.INFO,message) end end
local writes=0
local function P(name)
    local h=get_param_handle("F15IW_"..name)
    local last
    return {set=function(_,v) if v~=last then last=v;writes=writes+1;h:set(v) end end}
end
local RWR,ADI,ENG=1,2,3
local AOA_UNITS=10     -- DCS F-15C cockpit AOA units = degrees + 10 (HUD and gauge)
local END_FUEL_LB=1200 -- reserve the ENG page cruise data count down to (END FUEL)
local TAPE_K=0.0359    -- heading tape, display units per degree (Indicator/iews_adi.lua)
local TAPE_HALF=0.62
local page_p,blink_p,launch_p,rwr_ok_p,rwr_n_p,age_w_p=P("PAGE"),P("BLINK"),P("LAUNCH"),P("RWR_OK"),P("RWR_N"),P("AGE_W")
-- ECM status on the RWR page: -1 none shown (unknown), 0 off, 1 on, 2 failed
local ecm_p=P("ECM")
local SLOTS=16
local SYMBOL_PITCH=0.050 -- character pitch of the RWR symbols (display units), as Indicator/iews_rwr.lua
local slot={}
for i=1,SLOTS do
    local n="W"..i.."_"
    -- symbol as two character codes (byte values, 0 = none) and the offset
    -- that centres it: DCS turns a numeric string such as "29" into a number,
    -- so the symbol is never handed to the page as a string
    slot[i]={ON=P(n.."ON"),X=P(n.."X"),Y=P(n.."Y"),C1=P(n.."C1"),C2=P(n.."C2"),DX=P(n.."DX"),
        VIS=P(n.."VIS"),SIG=P(n.."SIG"),AIR=P(n.."AIR"),PRI=P(n.."PRI"),sig=0}
end
local a={}
for _,name in ipairs({"PITCH","ROLL","IAS","MACH","ALT","VVI","AOA","HDG","TURN","SLIP","STR_ON","STR_X","STR_BRG",
    "RPM_L","RPM_R","EGT_L","EGT_R","FF_L","FF_R","NOZ_L","NOZ_R","OIL_L","OIL_R","NOZ_OK","OIL_OK",
    "FUEL_TOT","RANGE","TIME_H","TIME_M","END_FUEL","ENG_OK"}) do a[name]=P(name) end

local page=RWR
local sensors=nil
local counter,blink_t=0,0
local last_stamp,w_stamp,age_w=nil,nil,999
local gs=nil        -- ground speed m/s from section P
local route_d=nil   -- distance to the current steerpoint, m (section S)
local route_b=nil   -- its bearing from the nose, degrees clockwise (section S)
local fuel_lb,flow_lbh=0,0
local arg_reader,arg_how=nil,nil
local arg_logged=0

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
local function wrap(v) return (v+math.pi)%(2*math.pi)-math.pi end
-- Canonical pitch [-90, 90] / roll [-180, 180], so the horizon stays
-- continuous through vertical and inverted attitudes.
local function attitude(pitch,roll)
    pitch,roll=wrap(pitch),wrap(roll)
    if pitch>math.pi/2 then pitch=math.pi-pitch;roll=wrap(roll+math.pi)
    elseif pitch<-math.pi/2 then pitch=-math.pi-pitch;roll=wrap(roll+math.pi) end
    return pitch,roll
end

local function refresh()
    page_p:set(page)
end

make_default_activity(0.02)
function post_initialize()
    page=RWR;counter=0;blink_t=0;last_stamp,w_stamp,age_w=nil,nil,999;gs,route_d,route_b,fuel_lb,flow_lbh=nil,nil,nil,0,0
    for _,s in ipairs(slot) do s.ON:set(0);s.C1:set(0);s.C2:set(0);s.DX:set(0);s.VIS:set(1);s.SIG:set(0);s.AIR:set(0);s.PRI:set(0);s.sig=0 end
    rwr_ok_p:set(0);rwr_n_p:set(0);launch_p:set(0);ecm_p:set(-1);age_w_p:set(age_w);a.ENG_OK:set(0);a.STR_ON:set(0)
    a.NOZ_OK:set(0);a.OIL_OK:set(0);a.END_FUEL:set(END_FUEL_LB)
    refresh()
    acquire()
    for _,command in ipairs({CMD.IEWS_RWR,CMD.IEWS_ADI,CMD.IEWS_ENG,CMD.IEWS_NEXT}) do dev:listen_command(command) end
    for n=1,20 do dev:listen_command(CMD.RB+n) end
    record("IEWS display device initialized (RWR / ADI / ENG); device=112 commands=32470-32473,32480-32499")
end

function SetCommand(command,value)
    if value<=0.5 then return end
    if command==CMD.IEWS_RWR or command==CMD.RB+8 then page=RWR
    elseif command==CMD.IEWS_ADI or command==CMD.RB+7 then page=ADI
    elseif command==CMD.IEWS_ENG or command==CMD.RB+9 then page=ENG
    elseif command==CMD.IEWS_NEXT then page=page%3+1 end
    refresh()
end

-- One read of the data file; sections or nil (missing, half-written, or the
-- same export cycle as last time).
local function read_sections()
    local file=io.open(data_path,"r")
    if not file then return nil end
    local text=file:read("*a");file:close()
    if type(text)~="string" then return nil end
    local stamp=text:match("^F15DL2 ([%d%.]+)\n")
    local cut=text:find("F15DL2END ",1,true)
    if not stamp or not cut or text:sub(cut):match("^F15DL2END ([%d%.]+)")~=stamp then return nil end
    if stamp==last_stamp then return nil end
    last_stamp=stamp
    local sections={}
    for key,body in text:sub(1,cut-1):gmatch("@(%u)\n([^@]*)") do sections[key]=body end
    return sections
end

-- RWR: emitter places on the scope (display units from the scope centre).
-- Missile guidance innermost, then lock / track, then search by signal
-- strength; a symbol that would overlap one already placed moves in or out.
local placed={}
local function free(x,y)
    for _,q in ipairs(placed) do
        local dx,dy=(x-q[1])/0.17,(y-q[2])/0.105
        if dx*dx+dy*dy<1 then return false end
    end
    return true
end
-- Moves tried in turn: along the bearing first (the bearing stays true),
-- then sideways by up to 20 degrees.
local MOVES={{0,0},{0.10,0},{-0.10,0},{0.20,0},{-0.20,0},{0,-10},{0,10},{0,-20},{0,20},{0.10,-10},{0.10,10},{-0.10,-10},{-0.10,10}}
local function place(az,r)
    for _,m in ipairs(MOVES) do
        local rr,a=r+m[1],math.rad(az+m[2])
        local x,y=rr*math.sin(a),rr*math.cos(a)
        if rr>=0.16 and rr<=0.66 and free(x,y) then return x,y end
    end
    return r*math.sin(math.rad(az)),r*math.cos(math.rad(az))
end
local function read_rwr(text)
    local lines={}
    if text then for line in text:gmatch("[^\r\n]+") do lines[#lines+1]=line end end
    local stamp,ok,n,ecm,ecm_fail
    if lines[1] then stamp,ok,n,ecm,ecm_fail=lines[1]:match("^RWR1 ([%d%.]+) (%d) (%d+) ?(%-?%d*) ?(%-?%d*)$") end
    stamp,ok,n,ecm,ecm_fail=tonumber(stamp),tonumber(ok),tonumber(n),tonumber(ecm),tonumber(ecm_fail)
    local e=lines[#lines] and tonumber((lines[#lines]:match("^END ([%d%.]+)$")))
    if not (stamp and e==stamp and n and #lines==n+2) then age_w=age_w+0.1;return end
    if stamp~=w_stamp then age_w=0;w_stamp=stamp else age_w=age_w+0.1 end
    rwr_ok_p:set(ok==1 and 1 or 0)
    -- ECM: failed (failure lamp) before on / off; nothing when unknown
    ecm_p:set((ecm_fail==1 and 2) or ((ecm==0 or ecm==1) and ecm) or -1)
    placed={}
    local launch=0
    local shown=0
    for i=1,SLOTS do
        local s=slot[i]
        local line=ok==1 and i<=n and lines[i+1]
        local id,az,power,prio,sig,air,b1,b2
        if line then
            id,az,power,prio,sig,air,b1,b2=line:match("^E (%-?%d+) (%S+) (%S+) (%S+) (%d) (%d) (%d+) (%d+)$")
        end
        az,power,sig,air,b1,b2=tonumber(az),tonumber(power),tonumber(sig),tonumber(air),tonumber(b1),tonumber(b2)
        if az and power and sig and air and b1 then
            local r=sig==2 and 0.20 or (sig==1 and 0.30 or 0.66-0.14*math.max(0,math.min(1,power)))
            local x,y=place(az,r)
            placed[#placed+1]={x,y}
            local ALPHA="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
            local function ok(b) return b and b>32 and b<127 and ALPHA:find(string.char(b),1,true) and b or nil end
            local c1,c2=ok(b1) or 85,ok(b2) or 0 -- 85 = "U"
            s.X:set(x);s.Y:set(y);s.C1:set(c1);s.C2:set(c2);s.DX:set(c2>0 and -SYMBOL_PITCH/2 or 0)
            s.SIG:set(sig);s.sig=sig;s.AIR:set(air);s.PRI:set(i==1 and 1 or 0);s.ON:set(1)
            if sig==2 then launch=1 end
            shown=shown+1
        else s.ON:set(0) end
    end
    rwr_n_p:set(shown);launch_p:set(launch)
end

-- Numbers after the keyword of the first line starting with key.
local function numbers(text,key)
    local line=text and text:match("^"..key.." [^\n]*") or (text and text:match("\n"..key.." [^\n]*"))
    local f={}
    if line then for v in line:gsub("^%s+",""):sub(#key+2):gmatch("%S+") do f[#f+1]=tonumber(v) or 0/0 end end
    return f
end
local function read_engine(text)
    local f=numbers(text,"ENG1")
    local stamp=f[1]
    local e=text and tonumber(text:match("END ([%d%.]+)"))
    if not (stamp and e==stamp and #f==10 and f[2]==1) then a.ENG_OK:set(0);flow_lbh=0;return end
    for i=3,10 do if f[i]~=f[i] then a.ENG_OK:set(0);flow_lbh=0;return end end
    local KG_LB=2.20462262
    local rl,rr,tl,tr,fl,fr,fi,fe=f[3],f[4],f[5],f[6],f[7],f[8],f[9],f[10]
    a.RPM_L:set(math.max(0,rl));a.RPM_R:set(math.max(0,rr))
    a.EGT_L:set(math.max(0,tl));a.EGT_R:set(math.max(0,tr))
    fl,fr=math.max(0,fl),math.max(0,fr)
    a.FF_L:set(fl*KG_LB*3600);a.FF_R:set(fr*KG_LB*3600)
    fuel_lb=(math.max(0,fi)+math.max(0,fe))*KG_LB
    flow_lbh=(fl+fr)*KG_LB*3600
    a.FUEL_TOT:set(fuel_lb)
    a.ENG_OK:set(1)
end

local function read_position(text)
    local v=text and text:match("POS1 [%d%.]+ 1 %S+ %S+ %S+ %S+ (%S+)")
    v=tonumber(v)
    gs=(v and v>=0) and v or nil
end

local function read_route(text)
    -- RTE1 <time> <n> <bearing> <distance> ...: the first pair is the current steerpoint
    local f=numbers(text,"RTE1")
    route_d,route_b=nil,nil
    if f[2] and f[2]>=1 and f[4] and f[4]>=0 then route_d,route_b=f[4],f[3] end
end

-- FC3 cockpit gauge arguments, scaled through the needle keys and dial
-- ticks of the F-15C cockpit model: nozzle 107/108 (needle from arg 0.058,
-- 20 % per 48.1 deg, 257 deg at 1 -> 100 % at 0.94), oil pressure 112/113
-- (316 deg at 1, 10 psi per 31.6 deg -> psi = 100 x arg). Read through
-- whichever cockpit call this DCS offers; the call used is logged once.
local function find_arg_reader()
    local tries={}
    if type(get_cockpit_draw_argument_value)=="function" then
        tries[#tries+1]={"get_cockpit_draw_argument_value",function(n) return get_cockpit_draw_argument_value(n) end}
    end
    if type(GetDevice)=="function" then
        tries[#tries+1]={"GetDevice(0):get_argument_value",function(n) return GetDevice(0):get_argument_value(n) end}
    end
    for _,t in ipairs(tries) do
        local ok,v=pcall(t[2],16)
        if ok and type(v)=="number" then arg_reader,arg_how=t[2],t[1];return end
    end
    arg_how="none"
end
local function arg(n)
    if not arg_reader then return nil end
    local ok,v=pcall(arg_reader,n)
    if ok and type(v)=="number" and v==v then return v end
    return nil
end
local function read_gauges()
    if not arg_how then find_arg_reader();record("IEWS ENG: cockpit gauge arguments via "..arg_how) end
    local nl,nr,ol,orr=arg(107),arg(108),arg(112),arg(113)
    if nl and nr then
        local function noz(v) return math.max(0,math.min(110,(v-0.0577)*113.3)) end
        a.NOZ_L:set(noz(nl));a.NOZ_R:set(noz(nr));a.NOZ_OK:set(1)
    else a.NOZ_OK:set(0) end
    if ol and orr then a.OIL_L:set(math.max(0,ol*100));a.OIL_R:set(math.max(0,orr*100));a.OIL_OK:set(1) else a.OIL_OK:set(0) end
    -- a few samples in dcs.log to check the scales against the gauges
    if arg_logged<6 and counter%250==0 then
        arg_logged=arg_logged+1
        record(string.format("IEWS ENG gauges: RPM arg %.3f/%.3f nozzle arg %s/%s oil arg %s/%s AOA arg %s",
            arg(16) or -1,arg(17) or -1,tostring(nl),tostring(nr),tostring(ol),tostring(orr),tostring(arg(7))))
    end
end

local function update_flight()
    local pitch,roll=read("getPitch"),read("getRoll")
    if pitch and roll then
        pitch,roll=attitude(pitch,roll)
        a.PITCH:set(pitch);a.ROLL:set(roll)
    end
    -- heading every update: the RWR compass rose and the ADI tape turn with it
    local hdg=read("getMagneticHeading") or read("getHeading")
    if hdg then a.HDG:set(math.deg(hdg)%360) end
    -- turn needle: standard rate (3 deg/s) on the inner marks (0.15 DU),
    -- stops at the end marks; slip ball inside its box
    local yaw=read("getRateOfYaw")
    if yaw then a.TURN:set(math.max(-0.30,math.min(0.30,math.deg(yaw)/3*0.15))) end
    local slide=read("getAngleOfSlide")
    if slide then a.SLIP:set(math.max(-0.125,math.min(0.125,-math.deg(slide)*0.025))) end
    if counter%5~=0 then return end
    local MS_KT=1.94384449
    local v=read("getIndicatedAirSpeed");if v then a.IAS:set(math.max(0,v*MS_KT)) end
    v=read("getMachNumber");if v then a.MACH:set(math.max(0,v)) end
    v=read("getBarometricAltitude");if v then a.ALT:set(v*3.2808399) end
    v=read("getVerticalVelocity");if v then a.VVI:set(v*196.850394) end
    v=read("getAngleOfAttack");if v then a.AOA:set(math.deg(v)+AOA_UNITS) end
    -- steering: steerpoint bearing on the heading tape (clamped to its ends)
    if route_b and hdg then
        local rel=(route_b+180)%360-180
        a.STR_X:set(math.max(-TAPE_HALF,math.min(TAPE_HALF,rel*TAPE_K)))
        a.STR_BRG:set((math.deg(hdg)+rel)%360)
        a.STR_ON:set(1)
    else a.STR_ON:set(0) end
    -- cruise data: fuel above END FUEL at the present flow and ground speed
    -- (true airspeed if the ground speed is not exported)
    local speed=gs or read("getTrueAirSpeed")
    local kt=speed and speed*MS_KT or 0
    local hours=flow_lbh>1 and math.max(0,fuel_lb-END_FUEL_LB)/flow_lbh or 0
    local minutes=math.floor(hours*60+0.5)
    a.TIME_H:set(math.floor(minutes/60));a.TIME_M:set(minutes%60)
    a.RANGE:set(hours*kt)
    read_gauges()
end

function update()
    counter=counter+1
    blink_t=blink_t+0.02
    if blink_t>=0.4 then blink_t=blink_t-0.4 end
    local blink=blink_t<0.2 and 1 or 0
    blink_p:set(blink)
    -- missile guidance symbols flash
    for _,s in ipairs(slot) do s.VIS:set((s.sig~=2 or blink==1) and 1 or 0) end
    if counter%50==1 then acquire() end
    if counter%5==0 then
        local sections=read_sections()
        if sections then
            read_rwr(sections.W)
            read_engine(sections.E)
            read_position(sections.P)
            read_route(sections.S)
        else age_w=age_w+0.1 end
        age_w_p:set(math.min(age_w,999))
        if age_w>2 then
            rwr_ok_p:set(0);launch_p:set(0);rwr_n_p:set(0);ecm_p:set(-1)
            for _,s in ipairs(slot) do s.ON:set(0) end
        end
    end
    update_flight()
end
need_to_be_closed=false
