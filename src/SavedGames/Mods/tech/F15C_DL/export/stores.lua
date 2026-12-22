-- Stores for the ARMT page (LoGetPayloadInfo, ownship export): one line per
-- station with a weapon code, the count and whether it is the selected one.
-- Section A of Logs/F15DL_data_v2.txt:
--   ARM1 <time> <ok 0/1> <stations> <selected station> <gun rounds>
--   P <station> <code> <count>
--   END <time>
-- codes: 0 empty, 1 AIM-9M, 2 AIM-9P, 3 AIM-9X, 4 AIM-9L, 5 AIM-7M, 6 AIM-7F,
--        7 AIM-7MH, 8 AIM-120B, 9 AIM-120C, 10 fuel tank, 11 AIM-7P, 12 AIM-9 other, 99 other
return function(C)
local M={}
local NAMES={ -- lower-case plain substrings of the weapon type name, first match wins
    {'aim-120c',9},{'aim_120c',9},{'aim-120',8},{'aim_120',8},
    {'aim-7mh',7},{'aim_7mh',7},{'aim-7p',11},{'aim_7p',11},{'aim-7f',6},{'aim_7f',6},{'aim-7',5},{'aim_7',5},
    {'aim-9x',3},{'aim_9x',3},{'aim-9p',2},{'aim_9p',2},{'aim-9l',4},{'aim_9l',4},{'aim-9m',1},{'aim_9m',1},{'aim-9',12},{'aim_9',12},
    {'fuel',10},{'tank',10},{'gal',10},
}
local cache,names={},{}
local function code_of(st)
    local w=type(st)=='table' and st.weapon
    if type(w)~='table' then return 0 end
    local a,b,c,d=w.level1,w.level2,w.level3,w.level4
    if not (C.num(a) and C.num(b) and C.num(c) and C.num(d)) then return 0 end
    local key=a..','..b..','..c..','..d
    if cache[key] then return cache[key] end
    local name,shown='',nil
    if type(LoGetNameByType)=='function' then
        local ok,n=pcall(LoGetNameByType,a,b,c,d)
        if ok and type(n)=='string' then name,shown=n:lower(),n end
    end
    local code=(a==4 or a==1) and 99 or 0
    for _,p in ipairs(NAMES) do if name:find(p[1],1,true) then code=p[2];break end end
    cache[key]=code;names[key]=shown or key
    return code
end
-- The stores by export index, logged when the loadout changes (at most 20
-- lines): FC3 lists its stations in pairs from both ends of the mission-
-- editor numbering, 1/2 = ME 1/11 ... 9/10 = ME 5/7, 11 = ME 6; the log shows
-- what each index holds so that the ARMT slots can be checked in a flight.
local loadout_sig,loadout_lines=nil,0
local function log_loadout(p)
    if loadout_lines>=20 then return end
    local parts={}
    for i=1,11 do
        local st=p.Stations[i]
        local text='-'
        if type(st)=='table' then
            local w=type(st.weapon)=='table' and st.weapon
            local key=w and (tostring(w.level1)..','..tostring(w.level2)..','..tostring(w.level3)..','..tostring(w.level4))
            text=string.format('%s x%d',(key and names[key]) or (key and 'type '..key) or 'empty',C.num(st.count,0))
            if type(st.CLSID)=='string' and st.CLSID~='' then text=text..' '..st.CLSID end
        end
        parts[#parts+1]=i..' '..text
    end
    local sig=table.concat(parts,' | ')
    if sig==loadout_sig then return end
    loadout_sig,loadout_lines=sig,loadout_lines+1
    C.log(log and log.INFO,'stores by export index: '..sig)
end
function M.append(parts,self,now,ctx)
    local p=ctx.payload
    if type(p)~='table' or type(p.Stations)~='table' then
        parts[#parts+1]=string.format('ARM1 %.3f 0 0 0 -1\nEND %.3f\n',now,now)
        return
    end
    local rows={}
    for i,st in pairs(p.Stations) do
        if type(i)=='number' and type(st)=='table' then
            local count=C.num(st.count,0)
            rows[#rows+1]={i,count>0 and code_of(st) or 0,count}
        end
    end
    table.sort(rows,function(a,b) return a[1]<b[1] end)
    pcall(log_loadout,p)
    local gun=type(p.Cannon)=='table' and C.num(p.Cannon.shells,-1) or -1
    parts[#parts+1]=string.format('ARM1 %.3f 1 %d %d %d\n',now,#rows,C.num(p.CurrentStation,0),gun)
    for _,r in ipairs(rows) do parts[#parts+1]=string.format('P %d %d %d\n',r[1],r[2],r[3]) end
    parts[#parts+1]=string.format('END %.3f\n',now)
end
return M
end
