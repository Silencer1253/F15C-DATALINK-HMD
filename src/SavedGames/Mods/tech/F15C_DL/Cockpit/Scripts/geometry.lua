-- Screen geometry shared by the MPCD page (built once per cockpit load) and the
-- cockpit device. Base pose: Indicator/mpcd_geometry.lua, then the optional user
-- override <mod>/geometry_user.lua, then the width/height saved by the CAL page
-- in Saved Games/DCS/Config/F15C_DL_calibration.lua (format 2). Returns
-- geo (as built) and the base width/height (what CAL reset returns to).
-- The calibration file is read as data: loaded with an empty environment
-- where loadfile/setfenv exist, so it can only return a table.
local function read_table(path)
    if loadfile then
        local chunk=loadfile(path)
        if not chunk then return nil end
        if setfenv then setfenv(chunk,{}) end
        local ok,t=pcall(chunk)
        return ok and t or nil
    end
    local ok,t=pcall(dofile,path)
    return ok and t or nil
end
return function(scripts,calibration_path)
    local geo=dofile(scripts.."Indicator/mpcd_geometry.lua")
    local ok,user=pcall(dofile,scripts.."../../geometry_user.lua")
    if ok and type(user)=="table" then
        for k,v in pairs(user) do if geo[k]~=nil and type(v)=="number" and v==v then geo[k]=v end end
    end
    local base_w,base_h=geo.width,geo.height
    local cal=read_table(calibration_path)
    if type(cal)=="table" and cal.format==2 then
        local w,h=tonumber(cal.width),tonumber(cal.height)
        if w and h and w==w and h==h and w>=0.05 and w<=0.25 and h>=0.05 and h<=0.25 then
            geo.width,geo.height=w,h
        end
    end
    return geo,base_w,base_h
end
