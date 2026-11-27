-- export_user.lua options: world=false (no world scan at all, radar-only
-- picture) and scan_min (minimum seconds between world scans); a broken file
-- is ignored. Runs on a private copy of the mod so the source tree stays clean.
-- usage: lua5.1 sim_user.lua   (F15_WRITEDIR selects the mod copy to test)
local base=os.getenv('F15_WRITEDIR') or (os.getenv('F15_ROOT') or '..')..'/sim/savedgames/DCS/'
local W='/tmp/f15user/DCS/'
assert(os.execute('rm -rf /tmp/f15user && mkdir -p '..W..'Mods/tech '..W..'Logs '..W..'Config && cp -rL '..base..'Mods/tech/F15C_DL '..W..'Mods/tech/')==0)
local getenv=os.getenv
os.getenv=function(k) if k=='F15_WRITEDIR' then return W end return getenv(k) end
SCENARIO='tws'
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
assert(S.WRITEDIR==W)
local root=W..'Mods/tech/F15C_DL/'
local user_file=root..'export_user.lua'
local calls={world=0,byid=0}
local world_api,byid_api=LoGetWorldObjects,LoGetObjectById
function LoGetWorldObjects(...) calls.world=calls.world+1;return world_api(...) end
function LoGetObjectById(...) calls.byid=calls.byid+1;return byid_api(...) end
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
-- Fresh export state (as at mission start) with the given export_user.lua, then 30 s at 50 fps.
local function fly(user_text)
    os.remove(user_file)
    if user_text then local f=assert(io.open(user_file,'w'));f:write(user_text);f:close() end
    for k in pairs(S.logs) do S.logs[k]=nil end
    calls.world,calls.byid=0,0
    F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil
    dofile(root..'f15dl_export.lua')
    for i=1,1500 do SIM.t=i*0.02;LuaExportAfterNextFrame() end
    local data=S.read(W..'Logs/F15DL_data_v2.txt') or ''
    local sections={}
    local cut=data:find('F15DL2END ',1,true)
    if cut then for key,body in data:sub(1,cut-1):gmatch('@(%u)\n([^@]*)') do sections[key]=body end end
    local log=table.concat(S.logs,'\n')
    return sections,log
end
-- 1. no file: L16 picture, world scanned about once a second (small mission)
local s,log=fly(nil)
check('default: L16 tracks (source 1)',s.T and s.T:find('^F15TRK2 [%d%.]+ 1 ')~=nil)
check('default: threat rows',s.H and not s.H:find('^F15THR1 [%d%.]+ 0\n'))
check('default: world scanned 20-31 times in 30 s ('..calls.world..')',calls.world>=20 and calls.world<=31)
check('default: plain install line',log:find('F-15C DL export hook installed v0.9.12\n',1,true)~=nil or log:find('F%-15C DL export hook installed v0%.9%.12$')~=nil)
-- 2. world=false: no world API calls at all, radar-only picture, no rings
s,log=fly('return {world=false}\n')
check('world=false: LoGetWorldObjects never called',calls.world==0)
check('world=false: LoGetObjectById never called ('..calls.byid..')',calls.byid==0)
check('world=false: radar-only tracks (source 0)',s.T and s.T:find('^F15TRK2 [%d%.]+ 0 ')~=nil)
check('world=false: no threat rows',s.H and s.H:find('^F15THR1 [%d%.]+ 0\n')~=nil)
check('world=false: radar section still written',s.R and s.R:find('^F15RAD2 ')~=nil)
check('world=false: noted in dcs.log',log:find('world scan off by export_user.lua',1,true)~=nil)
-- 3. scan_min=10: at most one scan per 10 s
s,log=fly('return {scan_min=10}\n')
check('scan_min=10: 3-4 scans in 30 s ('..calls.world..')',calls.world>=3 and calls.world<=4)
check('scan_min=10: L16 kept between scans',s.T and s.T:find('^F15TRK2 [%d%.]+ 1 ')~=nil)
check('scan_min=10: noted in dcs.log',log:find('world scan at least every 10 s',1,true)~=nil)
-- 4. scan_min out of range is clamped (0.01 -> 1 s)
s,log=fly('return {scan_min=0.01}\n')
check('scan_min=0.01 clamped to 1 s ('..calls.world..' scans)',calls.world>=20 and calls.world<=31)
check('scan_min=0.01: clamped value logged',log:find('world scan at least every 1 s',1,true)~=nil)
-- 5. a broken file is ignored
s,log=fly('return {world=\n')
check('broken export_user.lua ignored: L16 tracks',s.T and s.T:find('^F15TRK2 [%d%.]+ 1 ')~=nil and calls.world>=20)
check('broken export_user.lua: no exporter error',not log:find('exporter:',1,true))
os.remove(user_file)
print(fail==0 and 'ALL PASS' or ('FAILURES '..fail))
os.exit(fail==0 and 0 or 1)
