-- Load benchmark for a busy multiplayer mission: the TWS scenario plus N
-- ground units (SAM sites, EWRs, armour, trucks) and extra aircraft.
-- LoGetWorldObjects / LoGetObjectById return fresh tables on every call,
-- shaped like the real API (Type, Position, LatLongAlt, Flags), so the
-- allocation and garbage-collection cost is part of what is measured.
-- usage: lua5.1 bench_export.lua <ground units> [seconds] [fps]
SCENARIO='tws'
local N=tonumber(arg[1]) or 3000
local SECONDS=tonumber(arg[2]) or 20
local FPS=tonumber(arg[3]) or 60
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
local objects=LoGetWorldObjects('units')
math.randomseed(7)
local ground={'BTR-80','T-72B','ZU-23 Emplacement Closed','Ural-375','M-113','Leopard-2','SA-11 Buk LN 9A310M1',
    'SA-11 Buk SR 9S18M1','Kub 2P25 ln','Kub 1S91 str','Tor 9A331','Osa 9A33 ln','Strela-10M3','2S6 Tunguska',
    'Hawk ln','Hawk tr','Patriot ln','Patriot str','55G6 EWR','1L13 EWR','S-300PS 5P85C ln','S-300PS 40B6M tr',
    'SNR_75V','S_75M_Volhov','ZSU-23-4 Shilka','Gepard','KAMAZ Truck','GAZ-66','Infantry AK','Soldier M4'}
local id=5000
for g=1,math.ceil(N/6) do
    local side=(g%3==0) and 2 or 1
    local cx,cz=math.random(-300000,300000),math.random(-300000,300000)
    local base=math.random(1,#ground)
    for k=1,6 do
        if id-5000>=N then break end
        local name=ground[(base+k-2)%#ground+1]
        objects[id]={Name=name,CoalitionID=side,Coalition=side==1 and 'Enemies' or 'Allies',Country=side==1 and 0 or 2,
            GroupName='G'..g,UnitName='G'..g..'-'..k,Type={level1=2,level2=16,level3=k,level4=100+k},
            Position={x=cx+k*40,y=10,z=cz+k*25},Heading=0,Pitch=0,Bank=0,Flags={RadarActive=(k%2==0)}}
        id=id+1
    end
end
for a=1,60 do
    local side=(a%2==0) and 1 or 2
    objects[9000+a]={Name='Su-27',CoalitionID=side,Coalition='x',Country=0,GroupName='Air'..math.floor(a/2),UnitName='A'..a,
        Type={level1=1,level2=1,level3=1,level4=3},Position={x=math.random(-250000,250000),y=8000,z=math.random(-250000,250000)},
        Heading=math.random()*6.28,Pitch=0,Bank=0}
end
local count=0;for _ in pairs(objects) do count=count+1 end
local function copy(o)
    local t=o.Type;local p=o.Position;local f=o.Flags or {}
    return {Name=o.Name,CoalitionID=o.CoalitionID,Coalition=o.Coalition or 'x',Country=o.Country or 0,GroupName=o.GroupName,
        UnitName=o.UnitName or o.Name,Heading=o.Heading or 0,Pitch=o.Pitch or 0,Bank=o.Bank or 0,
        Type={level1=t.level1,level2=t.level2,level3=t.level3,level4=t.level4},
        Position={x=p.x,y=p.y,z=p.z},LatLongAlt={Lat=p.x*1e-5,Long=p.z*1e-5,Alt=p.y},
        Flags={RadarActive=f.RadarActive or false,Human=false,Jamming=false,IRJamming=false,Born=true,AI_ON=true,Invisible=false,Static=false}}
end
local calls={world=0,byid=0}
function LoGetWorldObjects(kind)
    calls.world=calls.world+1
    local out={}
    for k,o in pairs(objects) do out[k]=copy(o) end
    return out
end
function LoGetObjectById(i)
    calls.byid=calls.byid+1
    local o=objects[i];return o and copy(o) or nil
end
-- Export side
F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/f15dl_export.lua')
-- Cockpit side
PARAMS={};local sets=0
function get_param_handle(name) return {set=function(_,v) sets=sets+1;PARAMS[name]=v end,get=function() return PARAMS[name] or 0 end} end
function GetSelf() return {listen_command=function() end} end
function make_default_activity() end
function get_base_data() return {getMagneticHeading=function() return 0.8 end} end
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/Systems/f15dl_device.lua')
post_initialize()
local clock=os.clock
local frames,total,maxf,slow=0,0,0,0
local dev_total,dev_max,dev_n=0,0,0
local next_dev=0
local times={}
collectgarbage('collect')
local mem0=collectgarbage('count')
local memmax=mem0
for i=1,math.floor(SECONDS*FPS) do
    SIM.t=SIM.t+1/FPS
    local c0=clock()
    LuaExportAfterNextFrame()
    local dt=clock()-c0
    frames=frames+1;total=total+dt;times[#times+1]=dt
    if dt>maxf then maxf=dt end
    if dt>0.004 then slow=slow+1 end
    if SIM.t>=next_dev then
        next_dev=SIM.t+0.05
        local d0=clock();update();local dd=clock()-d0
        dev_total=dev_total+dd;dev_n=dev_n+1;if dd>dev_max then dev_max=dd end
    end
    local m=collectgarbage('count');if m>memmax then memmax=m end
end
table.sort(times)
local p99=times[math.floor(#times*0.99)]
print(string.format('objects %d | export: %.2f ms per second of flight, avg %.3f ms/frame, p99 %.2f ms, max %.2f ms, frames >4 ms: %d/%d | world scans %d, by-id %d',
    count,total/SECONDS*1000,total/frames*1000,p99*1000,maxf*1000,slow,frames,calls.world,calls.byid))
print(string.format('device: %.2f ms per second, avg %.3f ms/update, max %.2f ms | param sets %.0f per second | Lua memory peak %.0f KB',
    dev_total/SECONDS*1000,dev_total/dev_n*1000,dev_max*1000,sets/SECONDS,memmax))
print(string.format('display: tracks %s threats %s src %s',tostring(PARAMS.F15DL_COUNT),tostring(PARAMS.F15DL_THR_COUNT),tostring(PARAMS.F15DL_SRC)))
for _,l in ipairs(S.logs) do if l:find("perf",1,true) or l:find("device init",1,true) then print(l) end end
-- usage with a 4th argument "check": pass/fail limits for the offline suite.
if arg[4]=='check' then
    local fail=0
    local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
    local per_s=total/SECONDS*1000
    check(string.format('export below 40 ms per second of flight (%.1f)',per_s),per_s<40)
    check(string.format('under 2%% of frames above 4 ms (%d/%d)',slow,frames),slow<frames*0.02)
    check(string.format('world list read at most every 1.5 s at %d objects (%d scans in %d s)',count,calls.world,SECONDS),calls.world<=SECONDS/1.5+1)
    check(string.format('cockpit below 1000 parameter writes per second (%.0f)',sets/SECONDS),sets/SECONDS<1000)
    check(string.format('cockpit below 20 ms per second (%.1f)',dev_total/SECONDS*1000),dev_total/SECONDS*1000<20)
    check('picture still complete (tracks, rings, L16)',tonumber(PARAMS.F15DL_COUNT or 0)>0 and tonumber(PARAMS.F15DL_THR_COUNT or 0)>0 and PARAMS.F15DL_SRC==1)
    os.exit(fail==0 and 0 or 1)
end
