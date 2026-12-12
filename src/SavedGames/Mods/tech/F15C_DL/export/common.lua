-- Small helpers shared by the Export.lua side. Read-only: no aircraft commands.
local C={}
function C.safe(fn,...)
    if type(fn)~='function' then return nil end
    local ok,v=pcall(fn,...)
    if ok then return v end
end
function C.num(v,fallback)
    if type(v)=='number' and v==v and v>-1e12 and v<1e12 then return v end
    return fallback
end
function C.atan2(y,x)
    if math.atan2 then return math.atan2(y,x) end
    if x>0 then return math.atan(y/x) elseif x<0 then return math.atan(y/x)+(y>=0 and math.pi or -math.pi) end
    return y>0 and math.pi/2 or (y<0 and -math.pi/2 or 0)
end
function C.bit(v,mask) return math.floor(C.num(v,0)/mask)%2==1 end
function C.wrap180(deg) return ((deg+180)%360)-180 end
-- Target records arrive either bare or wrapped as {target={...}, DLZ={...}}.
function C.unwrap(w)
    if type(w)~='table' then return nil end
    if type(w.target)=='table' then return w.target end
    return w
end
function C.log(level,message)
    if log and log.write then log.write('F15DL',level or log.INFO,message) end
end
-- One level of a table for the log: 'key=value' sorted by key, numbers to 6
-- significant digits, strings cut to 24 characters, sub-tables as {n}; at
-- most 'limit' (40) fields.
function C.fields(t,limit)
    if type(t)~='table' then return type(t) end
    local keys={}
    for k in pairs(t) do keys[#keys+1]=k end
    table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
    local parts={}
    for i,k in ipairs(keys) do
        if i>(limit or 40) then parts[#parts+1]='...';break end
        local v,s=t[k],nil
        if type(v)=='number' then s=string.format('%.6g',v)
        elseif type(v)=='string' then s='"'..v:sub(1,24)..'"'
        elseif type(v)=='boolean' then s=tostring(v)
        elseif type(v)=='table' then local n=0;for _ in pairs(v) do n=n+1 end;s='{'..n..'}'
        else s=type(v) end
        parts[#parts+1]=tostring(k)..'='..s
    end
    return table.concat(parts,' ')
end
return C
