-- RWR picture for the IEWS display (LoGetTWSInfo, needs sensor export).
-- Symbols come from DCS's own RWR symbol table, read from the game folder at
-- run time (Scripts/Aircrafts/_Common/Cockpit/AN_ALR_SymbolsBase.lua: first the
-- emitter's type quadruple, then its type name); nothing of it is copied into
-- this mod. An emitter not in the table shows "U".
-- Section W of Logs/F15DL_data_v2.txt:
--   RWR1 <time> <ok 0/1> <emitters> <ecm> <ecm failed>
--     ecm: 1 on, 0 off, -1 unknown (LoGetSightingSystemInfo().ECM_on, sensor
--     export); ecm failed: 1 / 0, -1 unknown (LoGetMCPState().ECMFailure)
--   E <id> <azimuth deg, clockwise from the nose> <power 0-1> <priority>
--     <signal 0 search, 1 lock/track, 2 missile guidance> <air 0/1> <byte1> <byte2>
--   END <time>
-- At most 16 emitters, highest priority first.
return function(C)
local M={stats={tables=false,symbols=0,names=0}}
local by_type,by_name=nil,nil
local function load_tables()
    by_type,by_name={},{}
    if not (loadfile and setfenv) then return end
    local env=setmetatable({},{__index=_G})
    env.dofile=function(path)
        local f=assert(loadfile(path))
        setfenv(f,env)
        return f()
    end
    local f=loadfile('Scripts/Aircrafts/_Common/Cockpit/AN_ALR_SymbolsBase.lua')
    if not f then return end
    setfenv(f,env)
    local ok,err=pcall(f)
    if not ok then C.log(log and log.WARNING,'RWR symbol table not read: '..tostring(err));return end
    for _,s in ipairs(type(env.symbols)=='table' and env.symbols or {}) do
        local t,code=s[1],s[2]
        if type(t)=='table' and type(code)=='string' and t[4] then
            by_type[t[1]..','..t[2]..','..t[3]..','..t[4]]=code
            M.stats.symbols=M.stats.symbols+1
        end
    end
    for name,code in pairs(type(env.symbols_strings)=='table' and env.symbols_strings or {}) do
        if type(name)=='string' and type(code)=='string' then by_name[name]=code;M.stats.names=M.stats.names+1 end
    end
    M.stats.tables=true
end
local cache={}
local function levels(t)
    if type(t)~='table' then return nil end
    local a,b,c,d=t.level1 or t[1],t.level2 or t[2],t.level3 or t[3],t.level4 or t[4]
    if C.num(a) and C.num(b) and C.num(c) and C.num(d) then return a,b,c,d end
end
local ALPHABET='ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
local function symbol(t)
    if not by_type then load_tables() end
    local a,b,c,d=levels(t)
    if not a then return 'U',0 end
    local key=a..','..b..','..c..','..d
    local hit=cache[key]
    if hit then return hit[1],hit[2] end
    local code=by_type[key]
    if not code and type(LoGetNameByType)=='function' then
        local ok,name=pcall(LoGetNameByType,a,b,c,d)
        if ok and type(name)=='string' then code=by_name[name] end
    end
    code=type(code)=='string' and code:upper() or 'U'
    local clean={}
    for i=1,#code do local ch=code:sub(i,i);if ALPHABET:find(ch,1,true) then clean[#clean+1]=ch end end
    code=#clean>0 and table.concat(clean):sub(1,2) or 'U'
    cache[key]={code,a==1 and 1 or 0} -- level1 1 = airborne
    return code,a==1 and 1 or 0
end
local function signal(s)
    if type(s)~='string' then return 0 end
    s=s:lower()
    if s:find('missile',1,true) then return 2 end
    if s:find('lock',1,true) or s:find('track',1,true) then return 1 end
    return 0
end
-- ECM: the jammer switch as FC3's sighting system reports it, and its
-- failure lamp. Logged when the state changes (at most 40 lines).
local ecm_last,ecm_lines=nil,0
local function ecm_state(ctx)
    local on=-1
    local sight=ctx.sight
    if type(sight)=='table' and type(sight.ECM_on)=='boolean' then on=sight.ECM_on and 1 or 0 end
    local fail=-1
    local mcp=ctx.own_allowed and C.safe(LoGetMCPState) or nil
    if type(mcp)=='table' then fail=mcp.ECMFailure==true and 1 or 0 end
    local key=on..' '..fail
    if key~=ecm_last and ecm_lines<40 then
        ecm_lines=ecm_lines+1
        C.log(log and log.INFO,string.format('ECM %s%s',on==1 and 'on' or (on==0 and 'off' or 'unknown (no ECM_on in the sight table)'),
            fail==1 and ', failed' or (fail==-1 and ', failure lamp unknown' or '')))
    end
    ecm_last=key
    return on,fail
end
M.ecm_state=ecm_state
function M.append(parts,self,now,ctx)
    local info=ctx.sensor_allowed and C.safe(LoGetTWSInfo) or nil
    local list={}
    if type(info)=='table' and type(info.Emitters)=='table' then
        for _,e in pairs(info.Emitters) do
            if type(e)=='table' and C.num(e.Azimuth) then
                local code,air=symbol(e.Type)
                list[#list+1]={id=C.num(e.ID,0),az=C.wrap180(math.deg(e.Azimuth)),power=math.max(0,math.min(1,C.num(e.Power,0))),
                    prio=C.num(e.Priority,0),sig=signal(e.SignalType),air=air,code=code}
            end
        end
    end
    table.sort(list,function(x,y)
        if x.sig~=y.sig then return x.sig>y.sig end
        if x.prio~=y.prio then return x.prio>y.prio end
        return x.power>y.power end)
    local ok=type(info)=='table' and 1 or 0
    local ecm,ecm_fail=ecm_state(ctx)
    parts[#parts+1]=string.format('RWR1 %.3f %d %d %d %d\n',now,ok,math.min(#list,16),ecm,ecm_fail)
    for i=1,math.min(#list,16) do
        local e=list[i]
        parts[#parts+1]=string.format('E %d %.1f %.2f %.1f %d %d %d %d\n',e.id,e.az,e.power,e.prio,e.sig,e.air,
            e.code:byte(1) or 0,e.code:byte(2) or 0)
    end
    parts[#parts+1]=string.format('END %.3f\n',now)
end
return M
end
