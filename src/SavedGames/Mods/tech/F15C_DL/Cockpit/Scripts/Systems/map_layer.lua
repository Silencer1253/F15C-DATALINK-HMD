-- TSD map position (2.0). Reads section P of the data file (ownship x north /
-- z east in metres and the grid heading, 10 Hz) and drives the TSD map:
--   MAP_X, MAP_Y  map shift in display units at the selected range (the
--                 page has one tile set per range, see Indicator/tsd_map.lua)
--   MAP_ROT       map rotation, radians counter-clockwise = grid heading
--                 (heading up); follows the cockpit heading between files
--   MAP_POS       1 while the position is current
return function(cfg,P)
local M={}
local p={}
for _,name in ipairs({'MAP_X','MAP_Y','MAP_ROT','MAP_POS','AGE_P'}) do p[name]=P(name) end
local own,last_stamp,age=nil,nil,999
local offset=nil -- grid heading minus cockpit heading (radians), from the last file
function M.initialize()
    own,last_stamp,age,offset=nil,nil,999,nil
    p.MAP_X:set(0);p.MAP_Y:set(0);p.MAP_ROT:set(0);p.MAP_POS:set(0);p.AGE_P:set(age)
end
function M.read(dt,text,cockpit_heading)
    local stamp,ok,x,z,h
    if text then
        stamp,ok,x,z,h=text:match('POS1 ([%d%.]+) (%d) (%S+) (%S+) (%S+)')
        local e=text:match('END ([%d%.]+)')
        if e~=stamp then stamp=nil end
    end
    stamp,ok,x,z,h=tonumber(stamp),tonumber(ok),tonumber(x),tonumber(z),tonumber(h)
    if stamp and ok==1 and x and z and h then
        if stamp~=last_stamp then age=0;last_stamp=stamp else age=age+dt end
        own={x=x,z=z,h=h}
        if cockpit_heading then offset=(h-cockpit_heading+math.pi)%(2*math.pi)-math.pi end
    else age=age+dt end
    if age>2 then own=nil end
    p.AGE_P:set(math.min(age,999))
end
-- range_nm: selected range; k: display units per metre of the TSD view.
function M.project(k,cockpit_heading)
    if not own then p.MAP_POS:set(0);return end
    p.MAP_X:set(-own.z*k);p.MAP_Y:set(-own.x*k)
    local h=own.h
    if cockpit_heading and offset then h=cockpit_heading+offset end
    p.MAP_ROT:set(h);p.MAP_POS:set(1)
end
return M
end
