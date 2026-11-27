-- Numeric character bank: the cockpit side only ever receives byte values,
-- never strings, so no string or %c text controller is needed.
local M={length=10,alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-/.?'}
function M.clean(name)
    if type(name)~='string' or name=='' then return 'UNKNOWN' end
    name=name:upper():gsub('_','-'):gsub('[^A-Z0-9 /%.%-]',''):gsub('%s+',' '):gsub('^%s+',''):gsub('%s+$','')
    return name~='' and name:sub(1,M.length) or 'UNKNOWN'
end
function M.resolve(target,object,lookup)
    if type(target)~='table' then return '' end
    local t=target.type or target.Type
    if type(t)=='table' and type(lookup)=='function' then
        local a,b,c,d=t.level1 or t[1],t.level2 or t[2],t.level3 or t[3],t.level4 or t[4]
        if type(a)=='number' and type(b)=='number' and type(c)=='number' and type(d)=='number' then
            local ok,name=pcall(lookup,a,b,c,d)
            if ok and type(name)=='string' and name~='' then return M.clean(name) end
        end
    end
    return M.clean(type(object)=='table' and object.Name or target.Name)
end
function M.encode(stamp,name)
    local out={string.format('TYPE1 %.3f',stamp)}
    for i=1,math.min(#name,M.length) do out[#out+1]=tostring(name:byte(i)) end
    return table.concat(out,' ')..'\n'
end
function M.decode(line,stamp)
    if type(line)~='string' then return 'UNKNOWN' end
    local time,tail=line:match('^TYPE1 ([%d%.]+)(.*)$')
    if tonumber(time)~=stamp then return 'UNKNOWN' end
    local out={}
    for token in tail:gmatch('%S+') do
        local byte=tonumber(token)
        if not byte or byte~=math.floor(byte) or (byte~=32 and not M.alphabet:find(string.char(math.max(0,math.min(255,byte))),1,true)) then return 'UNKNOWN' end
        out[#out+1]=string.char(byte)
        if #out>M.length then return 'UNKNOWN' end
    end
    return #out>0 and table.concat(out) or 'UNKNOWN'
end
return M
