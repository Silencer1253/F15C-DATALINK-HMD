-- Runs f15dl_export.lua against a scripted F-15C scenario and checks files.
-- usage: lua5.1 sim_export.lua <scenario: tws|twsfc3|twszone|stt|sensor|denied|mig>
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
local scenario=SCENARIO or arg[1] or 'tws'
local earlier_calls=0
function LuaExportAfterNextFrame() earlier_calls=earlier_calls+1 end
local root=S.WRITEDIR..'Mods/tech/F15C_DL/'
for _,name in ipairs({'F15DL_data_v2.txt','F15DL_radar_trace.tsv','F15DL_modes_seen.txt'}) do os.remove(S.WRITEDIR..'Logs/'..name) end
F15DL_EXPORT_INSTALLED=nil
dofile(root..'f15dl_export.lua')
dofile(root..'f15dl_export.lua') -- second load must be a no-op (guard)
for i=1,120 do SIM.t=i*0.02;LuaExportAfterNextFrame() end
assert(earlier_calls==120,'earlier hook not chained: '..earlier_calls)
for _,l in ipairs(S.logs) do print('LOG',l) end
-- One data file per cycle: F15DL2 header, sections @R radar, @S status,
-- @T tracks, @H threats, F15DL2END footer with the same stamp.
local data=S.read(S.WRITEDIR..'Logs/F15DL_data_v2.txt')
local sections={}
if data then
    local stamp=data:match('^F15DL2 ([%d%.]+)\n')
    local cut=data:find('F15DL2END ',1,true)
    assert(stamp and cut and data:sub(cut):match('^F15DL2END ([%d%.]+)\n$')==stamp,'data file framing')
    for key,body in data:sub(1,cut-1):gmatch('@(%u)\n([^@]*)') do sections[key]=body end
    print('PASS data file framed (stamp '..stamp..'), sections '..(sections.R and 'R' or '-')..(sections.S and 'S' or '-')..(sections.T and 'T' or '-')..(sections.H and 'H' or '-'))
end
local function show(key,name)
    local text=sections[key]
    print('==== '..name..(text and '' or ' (missing)'))
    if text then io.write(text:sub(1,3000)) end
    return text
end
local tracks=show('T','tracks')
local status=show('S','status')
local threats=show('H','threats')
local radar=show('R','radar')
if scenario=='mig' then
    assert(tracks==nil and status==nil and radar==nil and threats==nil,'exported for a non F-15C aircraft')
    print('PASS mig: nothing exported for other aircraft')
    return
end
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
if scenario=='tws' then
    local rows={}
    for line in threats:gmatch('[^\n]+') do local v={};for t in line:gmatch('%S+') do v[#v+1]=tonumber(t) end;if #v==5 then rows[v[1]]=v end end
    check('SA-10 ring amber, 75 km',rows[10] and rows[10][2]==1 and rows[10][5]==75000)
    check('SA-11 ring amber',rows[11] and rows[11][2]==1)
    check('SA-6 radar off -> gray state',rows[6] and rows[6][2]==0)
    check('SA-2 without radar -> gray state',rows[2] and rows[2][2]==0)
    check('SA-15 close (inside 12 km)',rows[15] and rows[15][4]<rows[15][5])
    check('EWR label, no ring',rows[101] and rows[101][5]==0)
    check('hostile ship SA-N-6',rows[113]~=nil)
    check('friendly Patriot / ship not shown',rows[103]==nil and rows[119]==nil)
    check('AAA off by default',rows[111]==nil)
    local sa10=rows[10];check('SA-10 centre ~70 NM at rel 15 deg',sa10 and math.abs(sa10[4]/1852-70)<0.6 and math.abs(sa10[3]-15)<0.6)
    check('flight numbers 1..4 (own group by id)',tracks:find('\n101 3 [^\n]* 2\n') and tracks:find('\n102 3 [^\n]* 3\n') and tracks:find('\n103 3 [^\n]* 4\n'))
    check('hostile ship track class 5',tracks:find('\n581 5 ')~=nil)
    check('friendly ship track class 4',tracks:find('\n591 4 ')~=nil)
    check('ground SAM units are not air tracks',tracks:find('\n511 ')==nil)
    local br={};for t in status:match('BR1 ([^\n]+)'):gmatch('%S+') do br[#br+1]=tonumber(t) end
    -- target 301 at 40 true -> 34 magnetic; bullseye at 250 true from ownship -> ownship from bullseye 070 true -> 064 mag
    check('ownship->target 034 / 34 NM',br[2]==1 and br[3]==34 and math.abs(br[4]-34)<0.2)
    check('bullseye->ownship 064 / 46 NM',br[5]==1 and br[6]==64 and math.abs(br[7]-46)<0.2)
    check('bullseye->target valid',br[8]==1)
    local rte={};for t in status:match('RTE1 ([^\n]+)'):gmatch('%S+') do rte[#rte+1]=tonumber(t) end
    check('route current + 5 points',rte[2]==6 and math.abs(rte[3]-15)<0.01 and math.abs(rte[4]/1852-30)<0.01)
    local tgt={};for t in status:match('TGT1 ([^\n]+)'):gmatch('%S+') do tgt[#tgt+1]=tonumber(t) end
    check('target ground speed ~466 kt',math.abs(tgt[9]-240*1.943844)<1)
    check('bullseye symbol line',status:find('\nBUL1 [%d%.]+ 1 ')~=nil)
    check('launch zone of the primary (FC3 DLZ beside its record) with the shoot cue and the radar range (40 NM, the HUD scale top)',status:find('\nDLZ2 [%d%.]+ 1 74000%.0 61000%.0 27000%.0 900%.0 1 74080\n')~=nil)
    local logged=false
    for _,l in ipairs(S.logs) do if l:find('launch zone data present: RAERO 74000 RPI 61000 RTR 27000 RMIN 900 m',1,true) then logged=true end end
    check('first launch zone logged once',logged)
    local fields=nil
    for _,l in ipairs(S.logs) do if l:find('launch zone fields: ',1,true) then fields=(fields or 0)+1 end end
    local line=nil
    for _,l in ipairs(S.logs) do if l:find('launch zone fields: ',1,true) then line=l end end
    check('every field of the zone, its wrapper and the sight logged once: '..tostring(line and line:sub(1,160)),
        fields==1 and line:find('launch zone fields: RAERO=74000 RMIN=900 RPI=61000 RTR=27000 | lock record wrapper: DLZ={4} target={',1,true)~=nil
        and line:find('| sight: ',1,true)~=nil and line:find('LaunchAuthorized=true',1,true)~=nil and line:find('scale={',1,true)~=nil)
end
local function tgt_of(text) local v={};for t in text:match('TGT1 ([^\n]+)'):gmatch('%S+') do v[#v+1]=tonumber(t) end;return v end
local function has_log(text) for _,l in ipairs(S.logs) do if l:find(text,1,true) then return true end end return false end
if scenario=='twsfc3' then
    local t=tgt_of(status)
    check('FC3 TWS, 3 designated targets with flags 0x20 only: the first is the primary (source 1, 301 at 34 NM)',t[2]==1 and t[10]==1 and math.abs(t[3]/1852-34)<0.1)
    check('FC3 TWS: the primary\'s own launch zone',status:find('\nDLZ2 [%d%.]+ 1 74000%.0 61000%.0 27000%.0 900%.0 1 %d+\n')~=nil)
    check('FC3 TWS: HMD rows: 301 primary (lock 1), 302 and 303 designated (lock 2)',sections.M and sections.M:find('\n301 %d+ 1 ') and sections.M:find('\n302 %d+ 2 ') and sections.M:find('\n303 %d+ 2 '))
    check('FC3 TWS: lock list logged with the choice',has_log('locks: TWS, 3 records, primary #1 (first): #1 id 301 flags 32 zone 40.0/32.9 NM'))
    check('weapon station logged (CurrentStation 3: AIM-120)',has_log('weapon: CurrentStation 3: AIM-120'))
    check('stores logged by export index (ARMT slot check)',has_log('stores by export index: 1 AIM-9M x1 {X} | 2 Fuel tank 610 gal x1 {T} | 3 AIM-120C x1'))
end
if scenario=='twszone' then
    local t=tgt_of(status)
    check('two designated targets, only the second with a launch zone: that one is the primary (302)',t[2]==1 and t[10]==1 and status:find('\nDLZ2 [%d%.]+ 1 52000%.0 41000%.0 18000%.0 900%.0 0 %d+\n')~=nil)
    check('the choice logged (only launch zone)',has_log('primary #2 (only launch zone)'))
end
if scenario=='sensor' then
    check('sensor-only: no threat rings',threats:find('^F15THR1 [%d%.]+ 0\n')~=nil)
end
if scenario=='sensor' then
    check('sensor-only: track source 0 (own sensors)',tracks:find('^F15TRK2 [%d%.]+ 0 ')~=nil)
end
if scenario=='stt' then
    check('stt: target valid',status:find('\nTGT1 [%d%.]+ 1 ')~=nil)
    check('stt: a record without DLZ gives no launch zone (radar range still sent)',status:find('\nDLZ2 [%d%.]+ 0 0 0 0 0 0 %d+\n')~=nil)
    check('stt: no scan sector (flag 0)',radar:match('^F15RAD2 (%S+ %S+ %S+ %S+ %S+ %S+)'):match('(%S+)$')=='0')
end
if scenario=='denied' then
    check('denied: no tracks, source 2',tracks:find('^F15TRK2 [%d%.]+ 2 0\n')~=nil)
    check('denied: no threat rows',threats:find('^F15THR1 [%d%.]+ 0\n')~=nil)
end
os.exit(fail==0 and 0 or 1)
