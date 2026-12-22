-- End-to-end key injection: runs the bundled Quaggles injector against a
-- stubbed DCS input loader and checks that the F15DL commands get merged into
-- the F-15C keyboard and joystick profiles.
-- Game layouts:
--   split  : Mods/aircraft/F-15C/Input/<device>/default.lua  (DCS 2.9.31.29434, seen on a real install)
--   legacy : Mods/aircraft/Flaming Cliffs/Input/f-15c/<device>/default.lua  (older combined FC3)
-- usage: lua5.1 sim_quaggles.lua <package root> [split|legacy]
local root=assert(arg[1],'package root')
local layout=arg[2] or 'split'
local tmp='/tmp/f15_quaggles_'..layout..'/'
os.execute('rm -rf '..tmp..' && mkdir -p '..tmp..'game '..tmp..'sg')
local game,sg=tmp..'game/',tmp..'sg/'
local function write(p,t) local f=assert(io.open(p,'w'));f:write(t);f:close() end
-- Saved Games: the package's InputCommands tree; injector update/hash checks off, verbose log on.
os.execute('cp -r "'..root..'/SavedGames/InputCommands" '..sg)
-- (the injector joins this path with a Windows backslash; on Linux that is part of the file name)
write(sg..'InputCommands\\settings.lua','settings = {["disableDataLuaHashWarning"] = true, ["disableUpdateCheck"] = true, ["verboseLogging"] = true}\n')
-- Game: one base command per profile in the chosen layout.
local rel=layout=='split' and 'Mods/aircraft/F-15C/Input/' or 'Mods/aircraft/Flaming Cliffs/Input/f-15c/'
for _,dev in ipairs({'keyboard','joystick'}) do
    os.execute('mkdir -p "'..game..rel..dev..'"')
    write(game..rel..dev..'/default.lua','return {keyCommands = {{down = 3001, name = _("Base command"), category = _("Base")}}, axisCommands = {{action = 2001, name = _("Base axis")}}}\n')
end
-- DCS module stubs.
local logs={}
local function is_dir(p) local r=os.execute('test -d "'..p..'"');return r==0 or r==true end
package.preload['lfs']=function() return {
    writedir=function() return sg end,
    currentdir=function() return game end,
    attributes=function(p)
        local f=io.open(p,'r');if f and not is_dir(p) then f:close();return {mode='file'} end
        if f then f:close() end
        if is_dir(p) then return {mode='directory'} end
        return nil
    end,
    mkdir=function(p) os.execute('mkdir -p "'..p..'"');return true end,
} end
package.preload['log']=function() return {INFO=1,WARNING=2,ERROR=3,
    write=function(tag,level,msg) logs[#logs+1]=tostring(tag)..' ['..tostring(level)..'] '..tostring(msg) end} end
package.preload['Serializer']=function() return {new=function(file) return {serialize_sorted=function(_,name) file:write(name..' = {}\n') end} end} end
package.preload['MsgWindow']=function() error('no GUI in this test') end
package.preload['Input.Utils']=function() return {getDeviceTemplateName=function(n) return n end} end
-- The DCS profile loader: resolves loadfile through its own environment (the
-- injector replaces that environment), gives the chunk a profile environment
-- and runs it.
local loaderEnv=setmetatable({loadfile=function(p) return loadfile((p:gsub('^%./',game))) end},{__index=_G})
local function loadDeviceProfileFromFile(filename,deviceName,folder)
    local f,err=loadfile(filename)
    if not f then return nil,err end
    local env=setmetatable({filename=filename,folder=folder,deviceName=deviceName,_=function(s) return s end,
        join=function(a,b) for _,v in ipairs(b) do a[#a+1]=v end return a end},{__index=_G})
    setfenv(f,env)
    return f()
end
setfenv(loadDeviceProfileFromFile,loaderEnv)
local Data={loadDeviceProfileFromFile=loadDeviceProfileFromFile,getUiProfileName=function() return nil end}
package.preload['Input.Data']=function() return Data end
-- Load the bundled injector exactly as DCS would (game Scripts/Hooks).
dofile(root..'/DCSWorld/Scripts/Hooks/QuagglesInputCommandInjector.lua')
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..layout..': '..name);if not cond then fail=fail+1 end end
local installed=false
for _,l in ipairs(logs) do if l:find('Successfully injected function wrapper',1,true) then installed=true end end
check('injector installed its loader wrapper',installed)
for _,dev in ipairs({{'keyboard','Keyboard'},{'joystick','Joystick'}}) do
    local file='./'..rel..dev[1]..'/default.lua'
    local profile=Data.loadDeviceProfileFromFile(file,dev[2],'./'..rel..dev[1]..'/')
    local base,ours,codes,devices,categories,held=0,0,{},{},{},{}
    local hmd,hmd_codes,hmd_cat=0,{},{}
    local iews,iews_codes,iews_cat=0,{},{}
    for _,c in ipairs(profile and profile.keyCommands or {}) do
        if c.down==3001 then base=base+1 end
        if c.cockpit_device_id==110 then
            ours=ours+1;codes[c.down]=true;categories[c.category]=true
            if c.pressed then held[c.pressed]=c.down end
            if c.up then held.has_up=true end
        elseif c.cockpit_device_id==111 then
            hmd=hmd+1;hmd_codes[c.down]=true;hmd_cat[c.category]=true
            if c.up or c.pressed then held.has_up=true end
        elseif c.cockpit_device_id==112 then
            iews=iews+1;iews_codes[c.down]=true;iews_cat[c.category]=true
        end
    end
    local all_hmd=true
    for code=32440,32443 do if not hmd_codes[code] then all_hmd=false end end
    check(dev[1]..' gets the 4 HMD commands (32440-32443, device 111, category "F-15C DL HMD"; no AIM-9 cue 32444)',hmd==4 and all_hmd and not hmd_codes[32444] and hmd_cat['F-15C DL HMD']==true)
    check(dev[1]..' CAL arrows: held events 32417-32420, no key-up events',held[32417]==32407 and held[32418]==32408
        and held[32419]==32409 and held[32420]==32410 and not held.has_up)
    local all=true
    for code=32400,32414 do if not codes[code] then all=false end end
    for code=32421,32426 do if not codes[code] then all=false end end
    check(dev[1]..' keeps the base command',base==1)
    check(dev[1]..' gets all 21 F15DL PACS commands (32400-32414, 32421-32426, device 110)',ours==21 and all)
    check(dev[1]..' gets the 4 IEWS commands (32470-32473, device 112, category "F-15C DL IEWS")',iews==4 and iews_codes[32470] and iews_codes[32473] and iews_cat['F-15C DL IEWS']==true)
    check(dev[1]..' category "F-15C DL MPCD SIT"',categories['F-15C DL MPCD SIT']==true)
end
for _,l in ipairs(logs) do if l:find('Translated path',1,true) or l:find('Found merge',1,true) or l:find('Merge',1,true) then print('LOG',l) end end
os.exit(fail==0 and 0 or 1)
