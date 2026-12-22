-- Shared stubs for running the mod outside DCS (Lua 5.1).
local M={}
M.WRITEDIR=os.getenv('F15_WRITEDIR') or (os.getenv('F15_ROOT') or '..')..'/sim/savedgames/DCS/'
package.preload['lfs']=function()
    return {writedir=function() return M.WRITEDIR end,
        currentdir=function() return os.getenv('F15_GAMEDIR') or '.' end,
        attributes=function(path,what)
            local f=io.open(path,'rb')
            if not f then return nil end
            f:close()
            if what=='mode' then return 'file' end
            return {mode='file'}
        end}
end
M.logs={}
log={INFO=1,WARNING=2,ERROR=3,write=function(tag,level,msg)
    M.logs[#M.logs+1]=tag..' ['..tostring(level)..'] '..tostring(msg)
end}
function M.json(v,indent)
    local t=type(v)
    if t=='nil' then return 'null' end
    if t=='boolean' then return tostring(v) end
    if t=='number' then
        if v~=v then return '"nan"' end
        if v==math.huge or v==-math.huge then return '"inf"' end
        return string.format('%.10g',v)
    end
    if t=='string' then return string.format('%q',v):gsub('\\\n','\\n') end
    if t=='table' then
        local n=#v
        local isarray=true
        for k,_ in pairs(v) do if type(k)~='number' or k<1 or k>n or k~=math.floor(k) then isarray=false break end end
        local parts={}
        if isarray then
            for i=1,n do parts[i]=M.json(v[i]) end
            return '['..table.concat(parts,',')..']'
        end
        local keys={}
        for k,_ in pairs(v) do keys[#keys+1]=k end
        table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
        for _,k in ipairs(keys) do parts[#parts+1]=string.format('%q',tostring(k))..':'..M.json(v[k]) end
        return '{'..table.concat(parts,',')..'}'
    end
    return '"<'..t..'>"'
end
function M.write(path,text) local f=assert(io.open(path,'w'));f:write(text);f:close() end
function M.read(path) local f=io.open(path,'r');if not f then return nil end local t=f:read('*a');f:close();return t end
return M
