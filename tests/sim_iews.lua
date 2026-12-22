-- Export + PACS device (110) + IEWS display device (112) together on one
-- scenario (2.0): RWR emitter placement, the ADI and ENG page values and
-- the page buttons. Each device runs in its own environment, as in DCS.
-- usage: lua5.1 sim_iews.lua <scenario> <out.json> [step:command ...]
--   commands: rwr adi eng next rb<n> (IEWS), armt sit tsd map brt pb<n> (PACS)
SCENARIO=arg[1]
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
PARAMS={}
function get_param_handle(name) return {set=function(_,v) PARAMS[name]=v end,get=function() return PARAMS[name] or 0 end} end
local activity={}
function make_default_activity(dt) activity[#activity+1]=dt end
local listened={}
function GetSelf() return {listen_command=function(_,c) listened[c]=true end} end
local att={pitch=math.rad(4),roll=math.rad(20)}
function get_base_data()
    return {getMagneticHeading=function() return math.rad(39) end,getHeading=function() return math.rad(45) end,
        getBarometricAltitude=function() return 7620 end,getIndicatedAirSpeed=function() return 350/1.943844 end,
        getPitch=function() return att.pitch end,getRoll=function() return att.roll end,getMachNumber=function() return 0.86 end,
        getVerticalVelocity=function() return 6.1 end,getAngleOfAttack=function() return math.rad(4.2) end,
        getTrueAirSpeed=function() return 250 end,getRateOfYaw=function() return 0.05 end,
        getAngleOfSlide=function() return math.rad(1.5) end}
end
-- FC3 cockpit gauge arguments: nozzle 107/108, oil pressure 112/113
local ARGS={[16]=0.6,[17]=0.6,[107]=0.8,[108]=0.85,[112]=0.31,[113]=0.30,[7]=0.3}
function get_cockpit_draw_argument_value(n) return ARGS[n] or 0 end
local function load_device(path)
    local env=setmetatable({},{__index=_G})
    local f=assert(loadfile(path))
    setfenv(f,env);f()
    return env
end
F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/f15dl_export.lua')
local scripts=S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/'
local pacs=load_device(scripts..'Systems/f15dl_device.lua')
local iews=load_device(scripts..'Systems/iews_device.lua')
pacs.post_initialize();iews.post_initialize()
local CMD={rwr={iews,32470},adi={iews,32471},eng={iews,32473},next={iews,32472},
    armt={pacs,32421},sit={pacs,32422},tsd={pacs,32423},map={pacs,32425},brt={pacs,32426}}
for n=1,20 do CMD['rb'..n]={iews,32479+n};CMD['pb'..n]={pacs,32449+n} end
local plan={}
for i=3,#arg do local step,c=arg[i]:match('^(%d+):(%w+)$');plan[#plan+1]={tonumber(step),c} end
local steps=150
for _,p in ipairs(plan) do steps=math.max(steps,p[1]+60) end
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
local pacs_t=0
for step=1,steps do
    SIM.t=step*0.02
    LuaExportAfterNextFrame()
    for _,p in ipairs(plan) do if p[1]==step then local d=assert(CMD[p[2]],p[2]);d[1].SetCommand(d[2],1) end end
    pacs_t=pacs_t+0.02
    if pacs_t>=0.05-1e-9 then pacs_t=pacs_t-0.05;pacs.update() end
    iews.update()
end
for _,l in ipairs(S.logs) do if l:find('IEWS',1,true) or l:find('RWR',1,true) or l:find('exporter',1,true) then print('LOG',l) end end
check('IEWS device: activity 0.02 s, listens to 32470-32473 and display buttons 32480-32499',
    activity[2]==0.02 and listened[32470] and listened[32473] and listened[32480] and listened[32499])
-- DCS turns numeric strings into numbers, and a string format on a number
-- crashes the cockpit (2.0.0 first build): no string parameters at all.
local strings={}
for k,v in pairs(PARAMS) do if type(v)~='number' then strings[#strings+1]=k end end
check('every cockpit parameter is a number ('..#strings..' strings: '..table.concat(strings,' ',1,math.min(#strings,5))..')',#strings==0)
for i=1,16 do
    local a,b=PARAMS['F15IW_W'..i..'_C1'] or 0,PARAMS['F15IW_W'..i..'_C2'] or 0
    PARAMS['F15IW_W'..i..'_TXT']=(a>0 and string.char(a) or '')..(b>0 and string.char(b) or '')
end
if SCENARIO=='tws' then
    local shown,codes={},{}
    for i=1,16 do if PARAMS['F15IW_W'..i..'_ON']==1 then shown[#shown+1]=i;codes[#codes+1]=PARAMS['F15IW_W'..i..'_TXT'] end end
    print('RWR '..#shown..' emitters: '..table.concat(codes,' '))
    check('RWR picture current (RWR_OK 1), six emitters',PARAMS.F15IW_RWR_OK==1 and #shown==6)
    check('missile guidance first: SA-10 "10" red, innermost, launch cue',PARAMS.F15IW_W1_TXT=='10' and PARAMS.F15IW_W1_SIG==2
        and math.abs(math.sqrt(PARAMS.F15IW_W1_X^2+PARAMS.F15IW_W1_Y^2)-0.20)<1e-6 and PARAMS.F15IW_LAUNCH==1 and PARAMS.F15IW_W1_PRI==1)
    check('lock: MiG-29 "29" yellow, airborne hat, 5 deg left at 0.30',PARAMS.F15IW_W2_TXT=='29' and PARAMS.F15IW_W2_SIG==1 and PARAMS.F15IW_W2_AIR==1
        and PARAMS.F15IW_W2_X<0 and math.abs(PARAMS.F15IW_W2_X+0.30*math.sin(math.rad(5)))<1e-6)
    local function find(code) for _,i in ipairs(shown) do if PARAMS['F15IW_W'..i..'_TXT']==code then return i end end end
    local a,b=find('11'),nil
    for _,i in ipairs(shown) do if PARAMS['F15IW_W'..i..'_TXT']=='29' and PARAMS['F15IW_W'..i..'_SIG']==0 then b=i end end
    local dx=a and b and (PARAMS['F15IW_W'..a..'_X']-PARAMS['F15IW_W'..b..'_X'])/0.17
    local dy=a and b and (PARAMS['F15IW_W'..a..'_Y']-PARAMS['F15IW_W'..b..'_Y'])/0.105
    check('SA-11 and Su-27 on the same bearing do not overlap',dx and dx*dx+dy*dy>=1)
    check('unknown emitter shows U',find('U')~=nil)
    check('ADI: attitude, IAS 350, M 0.86, ALT 25000 ft, VVI 1200 fpm, HDG 039',
        math.abs(PARAMS.F15IW_PITCH-math.rad(4))<1e-9 and math.abs(PARAMS.F15IW_ROLL-math.rad(20))<1e-9 and math.abs(PARAMS.F15IW_IAS-350)<0.01
        and PARAMS.F15IW_MACH==0.86 and math.abs(PARAMS.F15IW_ALT-25000)<1 and math.abs(PARAMS.F15IW_VVI-1200.8)<0.1
        and math.abs(PARAMS.F15IW_HDG-39)<1e-6)
    check('ADI: AOA in cockpit units as the HUD (4.2 deg -> 14.2)',math.abs(PARAMS.F15IW_AOA-14.2)<1e-6)
    check('ADI: turn needle 2.86 deg/s -> 0.143, slip ball 1.5 deg -> -0.0375',
        math.abs(PARAMS.F15IW_TURN-math.deg(0.05)/3*0.15)<1e-6 and math.abs(PARAMS.F15IW_SLIP+0.0375)<1e-6)
    -- steerpoint 2: 060 true from the nose at 045 true -> 15 deg right; heading 039 magnetic -> 054
    check('ADI: steerpoint bug 15 deg right on the tape, bearing 054',PARAMS.F15IW_STR_ON==1
        and math.abs(PARAMS.F15IW_STR_X-15*0.0359)<0.002 and math.abs(PARAMS.F15IW_STR_BRG-54)<0.2)
    local fuel=(4950+1820)*2.20462262
    local flow=1.03*2.20462262*3600
    check('ENG: RPM, temperature, flow lb/h per engine',PARAMS.F15IW_ENG_OK==1 and PARAMS.F15IW_RPM_L==86.4 and PARAMS.F15IW_EGT_R==719
        and math.abs(PARAMS.F15IW_FF_L+PARAMS.F15IW_FF_R-flow)<0.01 and math.abs(PARAMS.F15IW_FUEL_TOT-fuel)<0.01)
    check('ENG: nozzle and oil from the cockpit gauges (80/85 % arg -> 84/90 %, 31/30 psi)',PARAMS.F15IW_NOZ_OK==1 and PARAMS.F15IW_OIL_OK==1
        and math.abs(PARAMS.F15IW_NOZ_L-(0.8-0.0577)*113.3)<1e-6 and math.abs(PARAMS.F15IW_OIL_L-31)<1e-6 and math.abs(PARAMS.F15IW_OIL_R-30)<1e-6)
    -- cruise data: fuel above END FUEL 1200 lb at the present flow, ground speed 240 m/s
    local hours=(fuel-1200)/flow
    local minutes=math.floor(hours*60+0.5)
    check('ENG: cruise range and time on the fuel above END FUEL ('..PARAMS.F15IW_TIME_H..':'..PARAMS.F15IW_TIME_M..', '..math.floor(PARAMS.F15IW_RANGE)..' NM)',
        PARAMS.F15IW_END_FUEL==1200 and PARAMS.F15IW_TIME_H==math.floor(minutes/60) and PARAMS.F15IW_TIME_M==minutes%60
        and math.abs(PARAMS.F15IW_RANGE-hours*240*1.94384449)<0.1)
    local want_ecm=({fail=2,none=-1})[os.getenv('F15_ECM') or '']
    check('ECM status on the RWR page: '..tostring(PARAMS.F15IW_ECM)..' (1 on; F15_ECM=fail -> 2 failed, none -> -1 not shown)',
        PARAMS.F15IW_ECM==(want_ecm or 1))
    check('page: '..tostring(PARAMS.F15IW_PAGE),PARAMS.F15IW_PAGE==(os.getenv('F15_EXPECT_PAGE') and tonumber(os.getenv('F15_EXPECT_PAGE')) or PARAMS.F15IW_PAGE))
end
-- VSD (2.0): the B-scope parameters from export section V, the status
-- lines and the tracks (PACS device 110, Systems/vsd_layer.lua).
local function V(k) return PARAMS['F15VSD_'..k] end
local GRID=0.875
if SCENARIO=='tws' or SCENARIO=='sensor' then
    check('VSD shown with the radar picture: range 40, TWS, PRF HI (current), 4 bars from 10 deg',V('ON')==1 and V('RDR')==1 and V('RNG')==40
        and V('MODE')==2 and V('PRF')==1 and V('BARS')==4 and V('BAR')>=1 and V('BAR')<=4)
    check('VSD scan limits at +-30 of 60 deg, azimuth caret inside them',V('SCAN_ON')==1 and math.abs(V('SCAN_L')+GRID/2)<1e-9
        and math.abs(V('SCAN_R')-GRID/2)<1e-9 and V('AZC_ON')==1 and math.abs(V('AZC_X'))<=GRID/2+1e-9)
    check('VSD acquisition symbol at the TDC (x 0.12, centred range 0.775)',V('ACQ_ON')==1 and math.abs(V('ACQ_X')-0.12*GRID)<1e-6
        and math.abs(V('ACQ_Y')-(-GRID+0.775*2*GRID))<1e-3)
    check('VSD window 1: primary target KTAS 466, aspect and heading set',V('TGT_ON')==1 and math.abs(V('TGT_KTAS')-240*1.943844)<0.5
        and V('TGT_ASP')>=0 and V('TGT_ASP')<=18 and V('TGT_HDG')>=0 and V('TGT_HDG')<360)
    check('VSD window 2: closure 1011 kt; launch zone RAERO 74 km on the 40 NM scale',V('CLS_ON')==1 and math.abs(V('CLS')-520*1.94384449)<0.5
        and V('DLZ_ON')==1 and math.abs(V('RAERO_Y')-(-GRID+74000/(40*1852)*2*GRID))<1e-3 and V('RC_ON')==1)
    check('VSD window 3: ground speed 466, true airspeed 496, destination 2 bearing-range',V('GS_ON')==1 and math.abs(V('GS')-240*1.94384449)<0.5
        and V('TAS_ON')==1 and math.abs(V('TAS')-255*1.94384449)<0.5 and V('DST_ON')==1 and V('DEST_N')==2 and math.abs(V('DST_RNG')-30)<0.1)
    check('VSD horizon and elevation caret',V('HOR_ON')==1 and V('ELC_ON')==1 and math.abs(V('ELC_Y'))<1e-9)
    local stars,dashed,solid,radar,pdt=0,0,0,0,0
    for i=1,24 do
        if V('C'..i..'_ON')==1 then
            if V('C'..i..'_STAR')==1 then stars=stars+1 end
            if V('C'..i..'_DL')>0 and V('C'..i..'_DASH')==1 then dashed=dashed+1 end
            if V('C'..i..'_DL')>0 and V('C'..i..'_DASH')==0 and V('C'..i..'_STAR')==0 then solid=solid+1 end
            if V('C'..i..'_RS')>0 then radar=radar+1 end
            if V('C'..i..'_RS')==4 then pdt=pdt+1 end
        end
    end
    print(string.format('VSD contacts: %d stars, %d dashed, %d solid datalink, %d radar symbols, %d PDT',stars,dashed,solid,radar,pdt))
    if SCENARIO=='tws' then
        check('VSD datalink picture: one primary star, the secondary lock solid, others dashed, radar hits marked',stars==1 and solid==1 and dashed>=3 and radar>=1)
        check('VSD ASE circle with the AIM-120 lock and the aircraft ID under the primary',V('ASE_ON')==1 and V('ASE_R')>=0.14 and V('ID_ON')==1)
    else
        check('VSD without datalink: radar symbols only, the primary as a PDT box',stars==0 and dashed==0 and solid==0 and pdt==1 and radar>=2)
    end
end
if SCENARIO=='denied' then
    check('no sensor export: VSD hidden (FC3 VSD shows)',(V('ON') or 0)==0)
    check('no RWR export: NO DATA (RWR_OK 0), no emitters',PARAMS.F15IW_RWR_OK==0 and (PARAMS.F15IW_W1_ON or 0)==0 and PARAMS.F15IW_LAUNCH==0)
    check('no sensor export: ECM state unknown, not shown (-1)',PARAMS.F15IW_ECM==-1)
end
if SCENARIO=='sensor' then
    check('ECM off from the sight table while the RWR picture is missing (0)',PARAMS.F15IW_ECM==0 and PARAMS.F15IW_RWR_OK==0)
end
for k,_ in pairs(PARAMS) do if k:match('^F15IW_W%d+_TXT$') then PARAMS[k]=nil end end
S.write(arg[2],S.json(PARAMS))
os.exit(fail==0 and 0 or 1)
