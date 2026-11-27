-- Radar cursor (TDC) on the SIT, end to end: export (cursor, the track next to
-- it, TDC range convention from the coverage span / locks / negative y) and
-- the cockpit device (cursor bars, coverage numbers, ring, CRSR target block).
-- usage: lua5.1 sim_cursor.lua [params.json]
SCENARIO='tws'
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
local NM,FT,RAD=1852,0.3048,math.pi/180
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end

-- Radar state driven by the test. Coverage: 'centred' / 'bottom' = the span
-- FC3 would report at the cursor range under that convention, 'fixed' = at 10 km.
local R={submode='RWS',x=0,y=0,scale=40*NM,el=0,el_size=10*RAD,cov='centred',lock=nil,on=true}
local own=LoGetSelfData().Position
local heading=math.rad(45)
function LoGetNavigationInfo() return {SystemMode={master='BVR',submode=R.submode}} end
function LoGetSightingSystemInfo()
    local r=R.cov=='centred' and (R.y+1)/2*R.scale or (R.cov=='bottom' and R.y*R.scale or 10000)
    return {Manufacturer='USA',radar_on=R.on,optical_system_on=false,scale={distance=R.scale,azimuth=60*RAD},
        ScanZone={position={azimuth=0,elevation=R.el,distance_manual=10000},size={azimuth=120*RAD,elevation=R.el_size},
            coverage_H={min=own.y+r*math.tan(R.el-R.el_size/2),max=own.y+r*math.tan(R.el+R.el_size/2)}},
        TDC={x=R.x,y=R.y}}
end
local function rec(id,flags)
    local o=SIM.objects[id];local dx,dz=o.Position.x-own.x,o.Position.z-own.z
    return {ID=id,type=o.Type,distance=math.sqrt(dx*dx+dz*dz),fim=math.atan2(dz,dx)-heading,fin=0.01,flags=flags,course=o.Heading,
        position={p=o.Position},convergence_velocity=500,velocity={x=240*math.cos(o.Heading),y=0,z=240*math.sin(o.Heading)}}
end
function LoGetLockedTargetInformation() if R.lock then return {rec(R.lock,2+8)} end return {} end
-- Where a track is on the B-scope: azimuth from the nose (deg), slant range (NM).
local function scope(id)
    local p=SIM.objects[id].Position
    local dx,dy,dz=p.x-own.x,p.y-own.y,p.z-own.z
    return math.deg(math.atan2(dz,dx)-heading),math.sqrt(dx*dx+dy*dy+dz*dz)/NM
end
-- TDC on a track under a convention.
local function aim(id,convention)
    local az,rng=scope(id)
    R.x=az/60
    R.y=convention==2 and rng*NM/R.scale or 2*rng*NM/R.scale-1
end

-- Cockpit stubs, export and device.
PARAMS={}
function get_param_handle(name) return {set=function(_,v) PARAMS[name]=v end,get=function() return PARAMS[name] or 0 end} end
function GetSelf() return {listen_command=function() end} end
function make_default_activity() end
function get_base_data()
    return {getMagneticHeading=function() return math.rad(39) end,getHeading=function() return math.rad(45) end}
end
local logs=S.WRITEDIR..'Logs/'
for _,n in ipairs({'F15DL_data_v2.txt','F15DL_radar_trace.tsv'}) do os.remove(logs..n) end
F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/f15dl_export.lua')
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/Systems/f15dl_device.lua')
post_initialize()
local cfg=dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/config.lua')
local function run(n) for _=1,n do SIM.t=SIM.t+0.05;LuaExportAfterNextFrame();update() end end
local function P(name) return PARAMS['F15DL_'..name] end
local function section(key)
    local data=S.read(logs..'F15DL_data_v2.txt') or ''
    return data:match('@'..key..'\n([^@]*)') or ''
end
local function nums(line) local v={};for t in (line or ''):gmatch('%S+') do v[#v+1]=tonumber(t) end;return v end
local function radar() return nums(section('R'):match('^F15RAD2 ([^\n]+)')) end
local function tgt() return nums(section('S'):match('\nTGT1 ([^\n]+)')) end
local function br() return nums(section('S'):match('\nBR1 ([^\n]+)')) end
local function logged(text) for _,l in ipairs(S.logs) do if l:find(text,1,true) then return true end end return false end
local function type_name()
    local out={}
    for i=1,cfg.type_length do local b=P('TYPE_C'..i);if b and b~=32 then out[#out+1]=string.char(b) end end
    return table.concat(out)
end
-- SIT position of (bearing rad, metres) at 80 NM, decentered.
local function sit(b,m) local oy=-cfg.decenter;local k=(cfg.compass-oy)/(80*NM);return m*k*math.sin(b),oy+m*k*math.cos(b) end

-- 1. RWS, nothing locked, cursor on bandit 302 (-1 deg, 35 NM, 27 kft) -----------------
aim(302,1)
run(10)
local v=radar()
check('F15RAD2 line with 18 numbers',#v==18)
check('cursor shown (RWS), convention 1 by default',v[3]==1 and v[18]==1 and v[11]==0)
check(string.format('hook on 302: bearing %.2f deg, %.2f NM',math.deg(v[13] or 0),(v[14] or 0)/NM),v[12]==1 and math.abs(math.deg(v[13])+1)<0.1 and math.abs(v[14]/NM-35)<0.05)
local rc=(R.y+1)/2*R.scale
check(string.format('coverage at the cursor: %.0f - %.0f m',v[16] or 0,v[17] or 0),v[15]==1 and math.abs(v[16]-(own.y+rc*math.tan(-5*RAD)))<2
    and math.abs(v[17]-(own.y+rc*math.tan(5*RAD)))<2)
local t=tgt()
check('target block from the cursor: source 2, hostile, 27 kft, 466 kt',#t==10 and t[2]==1 and t[10]==2 and t[7]==2 and math.abs(t[6]-27000*FT)<1 and math.abs(t[9]-466.5)<1)
local b=br()
check('ownship -> cursor track 038 magnetic / 35 NM',b[2]==1 and b[3]==38 and math.abs(b[4]-35)<0.1)
check('SIT: cursor bars, ring, coverage 6 / 44',P('CUR_ON')==1 and P('HK_ON')==1 and P('COV_ON')==1 and P('COV_LO')==6 and P('COV_HI')==44)
local hx,hy=sit(-1*RAD,35*NM)
check(string.format('SIT: ring on 302 (%.3f, %.3f), cursor on it',hx,hy),math.abs(P('HK_X')-hx)<0.002 and math.abs(P('HK_Y')-hy)<0.002
    and math.abs(P('CUR_X')-hx)<0.004 and math.abs(P('CUR_Y')-hy)<0.004)
check('SIT: target block CRSR, hostile, 27.0K, MIG-29S, readouts',P('TGT_ON')==1 and P('TGT_SRC')==2 and P('TGT_CLS')==2 and P('TGT_ALTK')==27
    and type_name()=='MIG-29S' and P('TBR_ON')==1 and P('TBR_B')==38)
if arg[1] then S.write(arg[1],S.json(PARAMS)) end

-- 2. Between 301 (-5 deg, 34 NM) and 302: the hook stays; on 301 it moves ----------------
local a1,r1=scope(301);local a2,r2=scope(302)
R.x=(a1+a2)/2/60;R.y=2*((r1+r2)/2)*NM/R.scale-1
run(4)
check('half way to 301: hook kept on 302',radar()[12]==1 and math.abs(math.deg(radar()[13])+1)<0.1)
aim(301,1);run(4)
check('on 301: hook moves to 301',math.abs(math.deg(radar()[13])+5)<0.1 and tgt()[10]==2)

-- 3. Nothing near the cursor; friendlies; ships; other modes; radar off -----------------
R.x,R.y=0.8,-0.9;run(4)
v=radar()
check('cursor far from every track: no hook, target block empty',v[3]==1 and v[12]==0 and tgt()[2]==0 and P('TGT_ON')==0 and P('HK_ON')==0 and P('CUR_ON')==1)
aim(202,1);run(4)
check('friendly 202 hooked: class 1, block FRND',radar()[12]==1 and tgt()[7]==1 and P('TGT_CLS')==1)
R.scale=80*NM;aim(581,1);run(4)
check('hostile ship 581 under the cursor: not hooked',radar()[12]==0)
R.scale=40*NM;aim(302,1);R.submode='VS';run(4)
check('VS (range axis is velocity): no cursor, no hook',radar()[3]==0 and radar()[12]==0 and P('CUR_ON')==0)
R.submode='TWS';run(4)
check('TWS: cursor and hook back',radar()[3]==1 and radar()[12]==1 and P('CUR_ON')==1)
R.on=false;run(4)
check('radar off: no cursor, no hook',radar()[2]==0 and radar()[3]==0 and P('CUR_ON')==0 and P('HK_ON')==0 and P('TGT_ON')==0)
R.on=true;R.submode='RWS'

-- 4. Convention 1 confirmed by the coverage span (cursor moving) ------------------------
for i=0,40 do R.x=0;R.y=0.30+i*0.01;run(2) end
check('coverage span confirms convention 1',logged('TDC range convention 1 (centred) from the altitude coverage span'))

-- 5. Lock made with the cursor ------------------------------------------------------------
aim(302,1);R.submode='RWS';run(4)
R.lock=302;R.submode='STT';run(4)
check('lock check logged (target 35.0 NM, centred 35.0, bottom-based 30.0)',logged('lock check 1: target 35.0 NM') and logged('centred 35.0 NM, bottom-based 30.0 NM'))
v=radar()
check('STT: SIT cursor and ring hidden, block shows the lock (source 1)',v[11]==1 and P('CUR_ON')==0 and P('HK_ON')==0 and tgt()[10]==1 and P('TGT_SRC')==1)
R.lock=nil;R.submode='RWS';run(4)

-- 6. A radar that counts from the bottom: the span says so, the cursor follows ----------
SIM.t=0 -- mission restart: everything learned is forgotten
R.cov='bottom'
for i=0,40 do R.x=0;R.y=0.30+i*0.01;run(2) end
check('coverage span switches to convention 2 (bottom-based)',logged('TDC range convention 2 (bottom-based) from the altitude coverage span'))
aim(302,2);run(4)
v=radar()
check(string.format('convention 2: cursor at y %.3f lands on 302 (hook, %.2f NM)',R.y,(v[14] or 0)/NM),v[18]==2 and v[12]==1 and math.abs(v[14]/NM-35)<0.05)
R.y=-0.5;run(12)
check('TDC y below zero: back to convention 1',logged('TDC range convention 1 (centred) from TDC y below zero') and radar()[18]==1)

-- 7. Trace -----------------------------------------------------------------------------------
local trace=S.read(logs..'F15DL_radar_trace.tsv') or ''
local rows=0;for _ in trace:gmatch('\n%d') do rows=rows+1 end
check('trace: header with coverage and convention columns, rows on cursor changes ('..rows..')',
    trace:find('^time\ton\trmode\tmode\ttdc_x\ttdc_y') and trace:find('\tcov_min\tcov_max\tdist_manual\tmap\tr_cov\t',1,true) and rows>=5 and rows<=600)
for _,l in ipairs(S.logs) do if l:find('cursor') then print('LOG',l) end end
print(fail==0 and 'PASS all cursor checks' or ('FAILURES '..fail))
os.exit(fail==0 and 0 or 1)
