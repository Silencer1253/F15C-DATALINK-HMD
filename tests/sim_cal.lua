-- CAL page behaviour: taps, held keys (DCS 'pressed' events), no runaway when
-- key-up events are missing, items MOVE/SIZE/DEPTH/ROT/TILT, save/load,
-- size applied at the next cockpit load, reset, old 0.9.x files ignored.
local S=dofile((os.getenv('F15_ROOT') or '..')..'/tests/stub_common.lua')
local scripts=S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/'
local calfile=S.WRITEDIR..'Config/F15C_DL_calibration.lua'
os.remove(calfile)
S.write(S.WRITEDIR..'Config/F15C_DL_calibration.txt','F15DLCAL1\ndx 0.050000\ndy -0.120000\nEND\n') -- a 0.9.x file
PARAMS={}
local listened={}
function get_param_handle(name) return {set=function(_,v) PARAMS[name]=v end,get=function() return PARAMS[name] or 0 end} end
function GetSelf() return {listen_command=function(_,c) listened[#listened+1]=c end} end
function make_default_activity() end
function get_base_data() return {getMagneticHeading=function() return 0.8 end} end
local function load_device()
    listened={}
    dofile(scripts..'Systems/f15dl_device.lua')
    post_initialize()
end
load_device()
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
local function near(a,b,eps) return a and b and math.abs(a-b)<=(eps or 1e-6) end
local function run(n,hold) for _=1,n do if hold then SetCommand(hold,1) end;update() end end
local geo=dofile(scripts..'Indicator/mpcd_geometry.lua')
local LEFT,RIGHT,UP,DOWN=32407,32408,32409,32410
local LEFT_H,RIGHT_H,UP_H,DOWN_H=32417,32418,32419,32420
local seen={};for _,c in ipairs(listened) do seen[c]=true end
check('listens to 32400-32414, held arrows 32417-32420, formats / map 32421-32426 and PACS buttons 32450-32469',#listened==45 and seen[32414] and seen[32417] and seen[32420] and seen[32426] and seen[32450] and seen[32469])
check('0.9.x calibration .txt ignored (zero offsets)',PARAMS.F15DL_CAL_DX==0 and PARAMS.F15DL_CAL_DY==0)
check('built size = cockpit-model size',near(PARAMS.F15DL_CAL_W_MM,geo.width*1000,1e-6) and near(PARAMS.F15DL_CAL_H_MM,geo.height*1000,1e-6))
-- Outside CAL nothing moves.
SetCommand(RIGHT,1);run(10,RIGHT_H)
check('arrows inert outside CAL',PARAMS.F15DL_CAL_DX==0)
SetCommand(32405,1);run(1)
check('CAL on: page 2, item MOVE',PARAMS.F15DL_PAGE==2 and PARAMS.F15DL_CAL_ITEM==1)
-- Taps: 'down' only, no key-up at all (the 0.9.1 failure case).
for _=1,3 do SetCommand(RIGHT,1);run(2) end
run(60)
check('3 taps = 3 steps (1.5 mm), nothing after 3 s without key-up',near(PARAMS.F15DL_CAL_DX_MM,1.5))
-- Old input files still send key-up with value 0: ignored.
SetCommand(RIGHT,0);run(5)
check('value-0 release events ignored',near(PARAMS.F15DL_CAL_DX_MM,1.5))
-- Hold 1 s: down + pressed every update -> 1 + repeats from 0.4 s, then stops on release.
SetCommand(UP,1);run(20,UP_H)
local held=PARAMS.F15DL_CAL_DY_MM
check('hold 1 s repeats (about 13 steps)',held>=5.5 and held<=7.0)
run(60)
check('movement stops when held events stop',near(PARAMS.F15DL_CAL_DY_MM,held))
-- Hold 2.5 s: accelerates after 1.5 s.
SetCommand(LEFT,1);run(50,LEFT_H)
check('long hold accelerates (4x after 1.5 s)',PARAMS.F15DL_CAL_DX_MM<1.5-30)
local dx=PARAMS.F15DL_CAL_DX_MM
run(40)
check('long hold stops on release',near(PARAMS.F15DL_CAL_DX_MM,dx))
-- 'pressed' events without any 'down': first one still moves one step.
SetCommand(DOWN_H,1);run(1)
check('pressed-only press = one step',near(PARAMS.F15DL_CAL_DY_MM,held-0.5))
-- 'pressed' first, 'down' in the same update: still one step.
SetCommand(DOWN_H,1);SetCommand(DOWN,1);run(1)
-- (previous press ended more than 0.15 s ago? no: run a gap first)
run(10);local y0=PARAMS.F15DL_CAL_DY_MM
SetCommand(DOWN_H,1);SetCommand(DOWN,1);run(1)
check('pressed+down of one press = one step',near(PARAMS.F15DL_CAL_DY_MM,y0-0.5))
-- SIZE: left/right = width, up/down = height; corner marks follow; restart flag.
SetCommand(32406,1)
check('item SIZE',PARAMS.F15DL_CAL_ITEM==2)
for _=1,4 do SetCommand(RIGHT,1);run(1) end
for _=1,2 do SetCommand(DOWN,1);run(1) end
local w,h=geo.width*1000+2,geo.height*1000-1
check('SIZE: width +2 mm, height -1 mm',near(PARAMS.F15DL_CAL_W_MM,w,1e-6) and near(PARAMS.F15DL_CAL_H_MM,h,1e-6))
local half=math.min(geo.width,geo.height)/2
check('corner marks at pending size (DU)',near(PARAMS.F15DL_CAL_CX,w/2000/half,1e-9) and near(PARAMS.F15DL_CAL_CXN,-w/2000/half,1e-9)
    and near(PARAMS.F15DL_CAL_CY,h/2000/half,1e-9))
check('restart notice on',PARAMS.F15DL_CAL_RESTART==1)
check('SIZE does not move the frame',PARAMS.F15DL_CAL_DZ==0)
-- DEPTH: up = farther (+dz), down = closer.
SetCommand(32406,1);SetCommand(UP,1);run(1);SetCommand(UP,1);run(1);SetCommand(DOWN,1);run(1)
check('item DEPTH: +0.5 mm net',PARAMS.F15DL_CAL_ITEM==3 and near(PARAMS.F15DL_CAL_DZ_MM,0.5))
SetCommand(32406,1);SetCommand(LEFT,1);run(1)
check('item ROT: +0.1 deg',PARAMS.F15DL_CAL_ITEM==4 and near(PARAMS.F15DL_CAL_ROLL_DEG,0.1))
SetCommand(32406,1);SetCommand(UP,1);run(1);SetCommand(RIGHT,1);run(1)
check('item TILT: pitch +0.2, yaw -0.2',PARAMS.F15DL_CAL_ITEM==5 and near(PARAMS.F15DL_CAL_PITCH_DEG,0.2) and near(PARAMS.F15DL_CAL_YAW_DEG,-0.2))
SetCommand(32406,1)
check('items wrap to MOVE',PARAMS.F15DL_CAL_ITEM==1)
-- Leaving CAL saves (Lua table, format 2).
check('unsaved before leaving',PARAMS.F15DL_CAL_SAVED==0)
SetCommand(32405,1);run(1)
local text=S.read(calfile) or ''
local ok,t=pcall(dofile,calfile)
check('saved on leaving CAL as format 2',ok and type(t)=='table' and t.format==2 and near(t.width*1000,w,1e-3) and near(t.dz,0.0005,1e-9))
check('file is a plain return table',text:match('\nreturn {format=2, dx=') ~=nil)
-- Next cockpit load: page and device use the saved size; restart notice off.
local scripts_geo=dofile(scripts..'geometry.lua')
local g2,bw,bh=scripts_geo(scripts,calfile)
check('next load: geometry uses saved size, base kept',near(g2.width*1000,w,1e-3) and near(g2.height*1000,h,1e-3) and near(bw,geo.width) and near(bh,geo.height))
PARAMS={};load_device()
check('device reload: offsets restored',near(PARAMS.F15DL_CAL_DZ_MM,0.5,1e-3) and near(PARAMS.F15DL_CAL_ROLL_DEG,0.1,1e-6))
check('device reload: restart notice off',PARAMS.F15DL_CAL_RESTART==0)
-- Reset returns to the cockpit-model pose and size.
SetCommand(32405,1);SetCommand(32412,1);run(1)
check('reset: zero offsets, model size, restart notice on',PARAMS.F15DL_CAL_DX==0 and PARAMS.F15DL_CAL_DZ==0
    and near(PARAMS.F15DL_CAL_W_MM,geo.width*1000,1e-6) and PARAMS.F15DL_CAL_RESTART==1)
SetCommand(32411,1);run(1)
check('save after reset',PARAMS.F15DL_CAL_SAVED==1)
-- Limits.
SetCommand(32406,1);SetCommand(32406,1)
SetCommand(UP,1);run(200,UP_H)
check('DEPTH clamps at +100 mm',near(PARAMS.F15DL_CAL_DZ_MM,100,1e-6))
-- Garbage file: ignored without error.
SetCommand(32405,1);run(1)
S.write(calfile,'return {format=2, dx=0/0, dy="x", width=9, height=0.12}\n')
PARAMS={};load_device()
local g3=scripts_geo(scripts,calfile)
check('garbage values ignored (NaN, text, out-of-range size)',PARAMS.F15DL_CAL_DX==0 and near(g3.width,geo.width)
    and near(PARAMS.F15DL_CAL_W_MM,geo.width*1000,1e-6) and PARAMS.F15DL_CAL_RESTART==0)
S.write(calfile,'os.exit(3)\n')
PARAMS={};load_device()
check('file with code: not run by the device',PARAMS.F15DL_CAL_DX==0)
os.remove(calfile);os.remove(S.WRITEDIR..'Config/F15C_DL_calibration.txt')
for _,l in ipairs(S.logs) do if l:find('calibration') or l:find('device initialized') then print('LOG',l) end end
os.exit(fail==0 and 0 or 1)
