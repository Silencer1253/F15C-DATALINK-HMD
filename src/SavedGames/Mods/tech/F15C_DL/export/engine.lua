-- Engine and fuel data for the IEWS ENG page (LoGetEngineInfo, ownship export).
-- Section E of Logs/F15DL_data_v2.txt:
--   ENG1 <time> <ok 0/1> <rpm L> <rpm R> <egt L> <egt R> <fuel flow L> <fuel flow R, kg/s>
--        <internal fuel kg> <external fuel kg>
--   END <time>
return function(C)
local M={}
local function pair(t)
    if type(t)~='table' then return -1,-1 end
    return C.num(t.left,-1),C.num(t.right,-1)
end
function M.append(parts,self,now,ctx)
    local e=ctx.own_allowed and C.safe(LoGetEngineInfo) or nil
    if type(e)=='table' then
        local rl,rr=pair(e.RPM)
        local tl,tr=pair(e.Temperature)
        local fl,fr=pair(e.FuelConsumption)
        parts[#parts+1]=string.format('ENG1 %.3f 1 %.1f %.1f %.0f %.0f %.4f %.4f %.0f %.0f\n',now,rl,rr,tl,tr,fl,fr,
            C.num(e.fuel_internal,-1),C.num(e.fuel_external,-1))
    else
        parts[#parts+1]=string.format('ENG1 %.3f 0 -1 -1 -1 -1 -1 -1 -1 -1\n',now)
    end
    parts[#parts+1]=string.format('END %.3f\n',now)
end
return M
end
