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
return C
