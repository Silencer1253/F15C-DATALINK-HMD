-- Robustness: torn files, stale data, garbage, mission restart (time rollback),
-- key handling, threat/centre toggles and slot capacity. v0.9.1+ file formats.
SCENARIO='tws'
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
PARAMS={}
function get_param_handle(name) return {set=function(_,v) PARAMS[name]=v end,get=function() return PARAMS[name] or 0 end} end
function GetSelf() return {listen_command=function() end} end
function make_default_activity() end
function get_base_data() return {getMagneticHeading=function() return 0.8 end,getBarometricAltitude=function() return 7000 end,getIndicatedAirSpeed=function() return 150 end} end
local logs=S.WRITEDIR..'Logs/'
os.remove(logs..'F15DL_data_v2.txt')
local data=logs..'F15DL_data_v2.txt'
F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/f15dl_export.lua')
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/Systems/f15dl_device.lua')
local cfg=dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/config.lua')
post_initialize()
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
local function run(steps,export)
    for _=1,steps do SIM.t=SIM.t+0.05;if export~=false then LuaExportAfterNextFrame() end;update() end
end
local function count(prefix,n) local c=0;for i=1,n do if PARAMS[prefix..i..'_ON']==1 then c=c+1 end end;return c end
run(40)
check('baseline target shown',PARAMS.F15DL_TGT_ON==1 and PARAMS.F15DL_W_OK==1 and PARAMS.F15DL_SRC==1)
check('baseline scan lines + lock line',PARAMS.F15DL_L1_ON==1 and PARAMS.F15DL_L2_ON==1 and PARAMS.F15DL_L3_ON==1)
check('baseline rings, route, bullseye readouts',PARAMS.F15DL_TH1_ON==1 and PARAMS.F15DL_ROUTE_N==6 and PARAMS.F15DL_BO_ON==1
    and PARAMS.F15DL_BT_ON==1 and PARAMS.F15DL_TBR_ON==1)
check('defaults DECENTERED 80 NM THRT on',PARAMS.F15DL_DCTR==1 and PARAMS.F15DL_RNG==80 and PARAMS.F15DL_THRT==1
    and math.abs(PARAMS.F15DL_OWN_Y+0.34)<1e-9)
local rings=count('F15DL_TH',cfg.threat_slots)
-- torn files for a few cycles: values must hold (no flicker)
for _=1,6 do
    -- caught half-written: header present, rest missing (no F15DL2END footer)
    S.write(data,'F15DL2 99.000\n@R\nF15RAD2 99.0\n@S\nF15SNS2 99.000 1 4 2 1 0 2\nTGT1 99.000 1 6')
    update()
end
check('torn status keeps target',PARAMS.F15DL_TGT_ON==1 and PARAMS.F15DL_W_OK==1 and PARAMS.F15DL_ROUTE_N==6)
check('torn tracks keep slots',PARAMS.F15DL_T1_ON==1 and PARAMS.F15DL_SRC==1)
check('torn radar keeps scan (<0.5s)',PARAMS.F15DL_L1_ON==1)
check('torn threats keep rings',count('F15DL_TH',cfg.threat_slots)==rings)
-- export stops: everything goes stale (tracks/status 1 s, radar 0.5 s, threats 2 s)
run(30,false)
check('stale -> NO DL',PARAMS.F15DL_SRC==-1 and PARAMS.F15DL_T1_ON==0 and PARAMS.F15DL_L3_ON==0)
check('stale -> target cleared',PARAMS.F15DL_TGT_ON==0 and PARAMS.F15DL_RMODE==-1 and PARAMS.F15DL_W_OK==0)
check('stale -> radar cleared',PARAMS.F15DL_L1_ON==0 and PARAMS.F15DL_L2_ON==0 and PARAMS.F15DL_RADAR_ON==0)
check('stale -> route/bullseye/readouts cleared',PARAMS.F15DL_S1_ON==0 and PARAMS.F15DL_L4_ON==0 and PARAMS.F15DL_ROUTE_N==0
    and PARAMS.F15DL_BULL_ON==0 and PARAMS.F15DL_TBR_ON==0 and PARAMS.F15DL_BO_ON==0 and PARAMS.F15DL_BT_ON==0)
check('rings still held at 1.5 s',PARAMS.F15DL_TH1_ON==1)
run(12,false)
check('stale -> rings cleared after 2 s',PARAMS.F15DL_TH1_ON==0 and PARAMS.F15DL_THR_COUNT==0)
-- garbage numbers
-- well framed file whose sections carry garbage numbers
S.write(data,'F15DL2 1.000\n@R\nF15RAD2 1.0 1 1 9 9 1 9 9 9 9 7 0 0 0 0 0 0 1\nEND 1.0\n@S\nF15SNS2 1.000 1 4 2 1 0 2\nTGT1 1.000 1 inf 0 0 1000 2 0 0 1\nEND 1.000\n'..
    '@T\nF15TRK2 1.000 1 1\n1 2 nan 5 5 5 0 0 0\nEND 1.000\n@H\nF15THR1 1.000 2\n10 1 nan 5 5\n11 1 30 -5 5\nEND 1.000\nF15DL2END 1.000\n')
update();update()
check('garbage rejected',PARAMS.F15DL_T1_ON==0 and PARAMS.F15DL_L1_ON==0 and PARAMS.F15DL_TH1_ON==0 and PARAMS.F15DL_TGT_ON==0)
-- mission restart: model time rolls back to 0, export resumes immediately
SIM.t=0
run(30)
check('restart recovers',PARAMS.F15DL_SRC==1 and PARAMS.F15DL_TGT_ON==1 and PARAMS.F15DL_L1_ON==1
    and PARAMS.F15DL_TH1_ON==1 and PARAMS.F15DL_ROUTE_N==6)
-- bullseye hook missing: symbol and bullseye readouts disappear, the rest stays
os.rename(logs..'F15DL_bullseye_v1.txt',logs..'F15DL_bullseye_v1.bak')
run(110)
check('no bullseye file -> no bullseye',PARAMS.F15DL_BULL_ON==0 and PARAMS.F15DL_BO_ON==0 and PARAMS.F15DL_BT_ON==0
    and PARAMS.F15DL_TBR_ON==1 and PARAMS.F15DL_TGT_ON==1)
os.rename(logs..'F15DL_bullseye_v1.bak',logs..'F15DL_bullseye_v1.txt')
run(110)
check('bullseye file back -> readouts',PARAMS.F15DL_BO_ON==1 and PARAMS.F15DL_BT_ON==1)
-- range limits
for _=1,10 do SetCommand(32404,1) end
check('range floor 5',PARAMS.F15DL_RNG==5)
for _=1,10 do SetCommand(32403,1) end
check('range ceiling 320',PARAMS.F15DL_RNG==320)
SetCommand(32402,1)
check('cycle wraps to 5',PARAMS.F15DL_RNG==5)
run(4)
-- 320 NM: everything inside, nothing over capacity in this scenario
for _=1,6 do SetCommand(32403,1) end
run(4)
check('320 NM shows all 14 tracks (12 air + 2 ships)',count('F15DL_T',cfg.capacity)==14 and PARAMS.F15DL_OVER==0 and PARAMS.F15DL_COUNT==14)
check('320 NM bullseye symbol inside',PARAMS.F15DL_BULL_ON==1)
-- threat rings toggle
SetCommand(32413,1);run(1)
check('THRT off hides rings',PARAMS.F15DL_THRT==0 and count('F15DL_TH',cfg.threat_slots)==0)
SetCommand(32413,1);run(1)
check('THRT on shows rings',PARAMS.F15DL_THRT==1 and PARAMS.F15DL_TH1_ON==1)
-- CENTERED / DECENTERED
SetCommand(32414,1);run(1)
check('CENTERED moves ownship to centre',PARAMS.F15DL_DCTR==0 and PARAMS.F15DL_OWN_Y==0)
SetCommand(32414,1);run(1)
check('DECENTERED again',PARAMS.F15DL_DCTR==1 and math.abs(PARAMS.F15DL_OWN_Y+cfg.decenter)<1e-9)
-- key release events (value 0) never toggle
local before={PARAMS.F15DL_THRT,PARAMS.F15DL_DCTR,PARAMS.F15DL_VIS,PARAMS.F15DL_RNG}
for c=32400,32414 do if c<32407 or c>32410 then SetCommand(c,0) end end
check('release events ignored',PARAMS.F15DL_THRT==before[1] and PARAMS.F15DL_DCTR==before[2] and PARAMS.F15DL_VIS==before[3]
    and PARAMS.F15DL_RNG==before[4])
-- toggle hides, CAL forces visible
SetCommand(32400,1);check('toggle hides',PARAMS.F15DL_VIS==0)
SetCommand(32405,1);check('CAL forces visible page 2',PARAMS.F15DL_VIS==1 and PARAMS.F15DL_PAGE==2)
SetCommand(32405,1);check('leaving CAL restores hidden',PARAMS.F15DL_VIS==0)
SetCommand(32400,1);check('toggle shows',PARAMS.F15DL_VIS==1 and PARAMS.F15DL_PAGE==1)
SetCommand(32401,1);check('page -> DIAG',PARAMS.F15DL_PAGE==0)
SetCommand(32401,1);check('page -> SIT',PARAMS.F15DL_PAGE==1)
-- CAL keys ignored outside CAL mode
local dx=PARAMS.F15DL_CAL_DX
SetCommand(32408,1);SetCommand(32408,0);SetCommand(32412,1)
check('CAL keys inert outside CAL',PARAMS.F15DL_CAL_DX==dx)
-- capacity / overflow with many aircraft
for id=1000,1300 do SIM.objects[id]={Name='Su-27',CoalitionID=1,GroupName='Swarm',Type={level1=1,level2=1,level3=1,level4=3},
    Position={x=math.random(-200000,200000),y=8000,z=math.random(-200000,200000)},Heading=0} end
run(60) -- new aircraft appear at the next full scan (1-20 s, adaptive)
check('capacity '..cfg.capacity..' filled, overflow counted',count('F15DL_T',cfg.capacity)==cfg.capacity and PARAMS.F15DL_OVER>0)
print('overflow +'..tostring(PARAMS.F15DL_OVER)..' count '..tostring(PARAMS.F15DL_COUNT))
-- threat slot limit: many SAM sites, never more than the slot count
for id=2000,2040 do SIM.objects[id]={Name='Tor 9A331',CoalitionID=1,GroupName='Tor-'..id,Type={level1=2,level2=16,level3=1,level4=1},
    Position={x=math.random(-150000,150000),y=0,z=math.random(-150000,150000)},Heading=0,Flags={RadarActive=true}} end
run(80)
check('threat slots capped at '..cfg.threat_slots,count('F15DL_TH',cfg.threat_slots)==cfg.threat_slots and PARAMS.F15DL_THR_COUNT<=40)
print('threat rows '..tostring(PARAMS.F15DL_THR_COUNT))
os.exit(fail==0 and 0 or 1)
