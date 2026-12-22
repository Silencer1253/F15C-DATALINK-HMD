-- GameGUI bullseye hook in a stubbed hooks environment.
-- Checks: the mission is read once per mission and only 15 s after the start
-- (not while a multiplayer client is still synchronising), file format, both
-- mission-table shapes, missing bullseye, no mission, errors contained, stop
-- before the read cancels it, clear on stop; the terrain marker (2.0).
local S=dofile((os.getenv('F15_ROOT') or '..')..'/tests/stub_common.lua')
local hook=S.WRITEDIR..'Scripts/Hooks/F15DL_bullseye.lua'
local out=S.WRITEDIR..'Logs/F15DL_bullseye_v1.txt'
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
local handler,mission
local reads,rt=0,1000
local forbidden={}
net={dostring_in=function() forbidden[#forbidden+1]='net.dostring_in' end}
local function current() reads=reads+1;return mission end
DCS={setUserCallbacks=function(h) handler=h end,getCurrentMission=function() return current() end,getRealTime=function() return rt end}
dofile(hook)
check('hook registered callbacks',type(handler)=='table' and type(handler.onSimulationStart)=='function'
    and type(handler.onSimulationFrame)=='function' and type(handler.onSimulationStop)=='function')
-- Run frames for the given number of real-time seconds (60 fps).
local function frames(seconds) for _=1,math.floor(seconds*60+0.5) do rt=rt+1/60;handler.onSimulationFrame() end end
-- Mission start, then 16 s of frames: returns whether the file existed at 14 s.
local function start()
    reads=0
    handler.onSimulationStart()
    frames(14)
    local early=S.read(out)~=nil or reads>0
    frames(2)
    return early
end
-- shape 1: {mission={coalition=...}} (DCS.getCurrentMission)
mission={mission={coalition={red={bullseye={x=-291014.0,y=617414.25}},blue={bullseye={x=-317948.31,y=635639.37}}}}}
local early=start()
check('mission not read during the first 14 s',early==false)
check('file written after 15 s (nested mission table)',S.read(out)=='F15BULL1 -291014.0 617414.2 -317948.3 635639.4\n')
check('mission read exactly once',reads==1)
frames(60)
check('not read again during the mission',reads==1)
local logged=false;for _,l in ipairs(S.logs) do if l:find('bullseye written (mission read in',1,true) then logged=true end end
check('read time logged',logged)
-- shape 2: coalition at top level
mission={coalition={blue={bullseye={x=10,y=20}}}}
start()
check('top-level coalition, red missing',S.read(out)=='F15BULL1 - - 10.0 20.0\n')
-- no mission available: no file (stale file removed at start)
mission=nil
start()
check('no mission -> no file',S.read(out)==nil)
-- getCurrentMission throws: no crash, no file
DCS.getCurrentMission=function() error('boom') end
local ok=pcall(start)
check('error contained',ok and S.read(out)==nil)
-- stop before the read: nothing is read or written
DCS.getCurrentMission=function() return current() end
mission={mission={coalition={blue={bullseye={x=1,y=2}}}}}
reads=0
handler.onSimulationStart();frames(5);handler.onSimulationStop();frames(20)
check('stop within 15 s cancels the read',reads==0 and S.read(out)==nil)
-- written again on the next mission, then cleared on stop
start()
check('written again',S.read(out)~=nil)
handler.onSimulationStop()
check('stop removes the file',S.read(out)==nil)
-- session flag for the HMD (AIM-9 cue: single player only)
local ses=S.WRITEDIR..'Logs/F15DL_session_v1.txt'
DCS.isMultiplayer=function() return false end
DCS.isServer=function() return false end
handler.onSimulationStart()
check('session: single player written at the start',S.read(ses)=='F15SES1 0 0\n')
DCS.isMultiplayer=function() return true end
frames(5)
check('session: not re-checked before 10 s',S.read(ses)=='F15SES1 0 0\n')
frames(6)
check('session: multiplayer picked up within 10 s',S.read(ses)=='F15SES1 1 0\n')
DCS.isServer=function() return true end
frames(11)
check('session: hosting a server shows as multiplayer + server',S.read(ses)=='F15SES1 1 1\n')
handler.onSimulationStop()
check('session: file removed on stop',S.read(ses)==nil)
DCS.isMultiplayer=nil;DCS.isServer=nil
handler.onSimulationStart()
check('session: unknown (no DCS.isMultiplayer) counts as multiplayer',S.read(ses)=='F15SES1 1 0\n')
DCS.isMultiplayer=function() error('boom') end
handler.onSimulationStop();handler.onSimulationStart()
check('session: an error counts as multiplayer',S.read(ses)=='F15SES1 1 0\n')
handler.onSimulationStop()
-- 2.0: terrain marker for the TSD map, written when a mission starts loading
local ter=S.WRITEDIR..'Logs/F15DL_terrain_v1.txt'
mission={mission={theatre='Caucasus',coalition={}}}
check('terrain callback present',type(handler.onMissionLoadBegin)=='function')
handler.onMissionLoadBegin()
check('terrain marker: theatre and game folder',S.read(ter)=='F15TER1\nCaucasus\n'..(os.getenv('F15_GAMEDIR') or '.')..'\n')
mission={theatre='Syria'}
handler.onMissionLoadBegin()
check('terrain marker: top-level theatre',S.read(ter)=='F15TER1\nSyria\n'..(os.getenv('F15_GAMEDIR') or '.')..'\n')
mission={mission={}}
handler.onMissionLoadBegin()
check('terrain marker: no theatre -> no (stale) file',S.read(ter)==nil)
DCS.getCurrentMission=function() error('boom') end
check('terrain marker: error contained',pcall(handler.onMissionLoadBegin) and S.read(ter)==nil)
DCS.getCurrentMission=function() return current() end
check('no net.dostring_in use',#forbidden==0)
-- the hook source must not reference unsafe APIs at all
local src=S.read(hook):gsub('%-%-[^\n]*','') -- code only, comments removed
check('source free of dostring_in / loadstring / setUserCallbacks misuse',not src:find('dostring') and not src:find('loadstring')
    and select(2,src:gsub('setUserCallbacks',''))==1)
for _,l in ipairs(S.logs) do print('LOG',l) end
os.exit(fail==0 and 0 or 1)
