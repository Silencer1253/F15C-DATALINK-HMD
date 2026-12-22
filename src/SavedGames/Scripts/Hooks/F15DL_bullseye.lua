-- F-15C DL: writes this mission's bullseye coordinates for the SIT readouts,
-- and whether this is a multiplayer session (for the HMD: its experimental
-- AIM-9 head cue only works in single player).
-- GameGUI user hook. Read-only: uses DCS.getCurrentMission(),
-- DCS.isMultiplayer() and DCS.isServer() only. It does not call
-- net.dostring_in and needs no autoexec.cfg / unsafe-API setting.
-- The mission table of a big multiplayer mission is large, so it is read once
-- per mission and 15 s after the start, not while the client is still
-- synchronising with the server.
-- Logs/F15DL_session_v1.txt: "F15SES1 <multiplayer 0/1> <server 0/1>",
-- written at the start and re-checked every 10 s; unknown counts as
-- multiplayer.
-- Logs/F15DL_terrain_v1.txt (2.0, for the TSD map): "F15TER1", the theatre
-- name and the game folder, written when a mission starts loading, before
-- the cockpit is built; the TSD reads that theatre's raster chart index.
local lfs=require('lfs')
local path=lfs.writedir()..'Logs/F15DL_bullseye_v1.txt'
local session_path=lfs.writedir()..'Logs/F15DL_session_v1.txt'
local terrain_path=lfs.writedir()..'Logs/F15DL_terrain_v1.txt'
local DELAY=15
local function record(message) if log and log.write then log.write('F15DL',log.INFO,message) end end
local function clear() if os and os.remove then pcall(os.remove,path) end end
local function num(v) return type(v)=='number' and v==v and math.abs(v)<1e9 end
local clock=(os and os.clock) or function() return 0 end
local function write_bullseye()
    clear()
    local t0=clock()
    local ok,current=pcall(DCS.getCurrentMission)
    local spent=(clock()-t0)*1000
    local mission=ok and type(current)=='table' and (type(current.mission)=='table' and current.mission or current) or nil
    local coalitions=type(mission)=='table' and mission.coalition
    if type(coalitions)~='table' then record('bullseye: mission table not available');return end
    local function point(side)
        local c=coalitions[side];local b=type(c)=='table' and c.bullseye
        if type(b)=='table' and num(b.x) and num(b.y) then return string.format('%.1f %.1f',b.x,b.y) end
        return '- -'
    end
    local f=io.open(path,'w')
    if f then f:write('F15BULL1 '..point('red')..' '..point('blue')..'\n');f:close() end
    record(string.format('bullseye written (mission read in %.0f ms)',spent))
end
local session_text,session_due=nil,nil
local function flag(fn)
    if type(fn)~='function' then return nil end
    local ok,v=pcall(fn)
    if ok and type(v)=='boolean' then return v end
    return nil
end
local function write_session()
    local mp=flag(DCS.isMultiplayer)
    local server=flag(DCS.isServer)
    local text=string.format('F15SES1 %d %d\n',mp==false and 0 or 1,server==true and 1 or 0)
    if text==session_text then return end
    local f=io.open(session_path,'w')
    if f then f:write(text);f:close();session_text=text end
    record('session: '..(mp==false and 'single player' or (mp==true and 'multiplayer' or 'unknown (treated as multiplayer)')))
end
local function clear_session() session_text=nil;if os and os.remove then pcall(os.remove,session_path) end end
local due=nil
local function now()
    if DCS.getRealTime then
        local ok,t=pcall(DCS.getRealTime)
        if ok and type(t)=='number' then return t end
    end
    return clock()
end
local function write_terrain()
    if os and os.remove then pcall(os.remove,terrain_path) end
    local t0=clock()
    local ok,current=pcall(DCS.getCurrentMission)
    local mission=ok and type(current)=='table' and (type(current.mission)=='table' and current.mission or current) or nil
    local theatre=type(mission)=='table' and mission.theatre
    if type(theatre)~='string' or theatre=='' then record('terrain: theatre not found in the mission');return end
    local root=lfs.currentdir()
    local f=io.open(terrain_path,'w')
    if f then f:write('F15TER1\n'..theatre..'\n'..tostring(root)..'\n');f:close() end
    record(string.format('terrain marker: %s, game folder %s (mission read in %.0f ms)',theatre,tostring(root),(clock()-t0)*1000))
end
local handler={}
function handler.onMissionLoadBegin()
    local ok,err=pcall(write_terrain)
    if not ok then record('terrain hook error: '..tostring(err)) end
end
function handler.onSimulationStart()
    clear()
    due=now()+DELAY
    clear_session()
    local ok,err=pcall(write_session)
    if not ok then record('session hook error: '..tostring(err)) end
    session_due=now()+10
end
function handler.onSimulationFrame()
    local t=now()
    if due and t>=due then
        due=nil
        local ok,err=pcall(write_bullseye)
        if not ok then record('bullseye hook error: '..tostring(err)) end
    end
    if session_due and t>=session_due then
        session_due=t+10
        local ok,err=pcall(write_session)
        if not ok then record('session hook error: '..tostring(err)) end
    end
end
function handler.onSimulationStop() due=nil;clear();session_due=nil;clear_session() end
DCS.setUserCallbacks(handler)
record('bullseye hook loaded')
