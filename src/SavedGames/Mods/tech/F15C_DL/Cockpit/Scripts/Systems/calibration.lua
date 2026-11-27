-- Live overlay alignment (CAL page). Offsets are applied through indicator
-- controllers; the screen size is applied when the cockpit is next loaded.
-- Items: 1 MOVE   left/right/up/down move the frame in the screen plane
--        2 SIZE   left/right = width, up/down = height (next cockpit load)
--        3 DEPTH  up = farther away, down = closer (along the screen normal)
--        4 ROT    left/right turn the frame in its plane
--        5 TILT   up/down = pitch, left/right = yaw
-- Keys: every 'down' event is one step. While a key is held DCS sends
-- 'pressed' events; after 0.4 s each update with such events moves one more
-- step (4x after 1.5 s), and movement stops as soon as they stop arriving.
-- Key-up events are not used at all, so a lost key-up cannot leave it moving.
-- Saved as a small Lua table (format 2) that the MPCD page also reads for
-- the size. Files from 0.9.0-0.9.2 (F15C_DL_calibration.txt, offsets from an
-- estimated pose) are not read.
return function(cfg,P,path,size)
local M={}
local keys={'dx','dy','dz','roll','pitch','yaw'}
local limits={dx=.10,dy=.10,dz=.10,roll=20,pitch=30,yaw=30}
local handles={dx=P('CAL_DX'),dy=P('CAL_DY'),dz=P('CAL_DZ'),roll=P('CAL_ROLL'),pitch=P('CAL_PITCH'),yaw=P('CAL_YAW')}
local shown={dx=P('CAL_DX_MM'),dy=P('CAL_DY_MM'),dz=P('CAL_DZ_MM'),roll=P('CAL_ROLL_DEG'),pitch=P('CAL_PITCH_DEG'),yaw=P('CAL_YAW_DEG')}
local item_param,saved_param,active_param=P('CAL_ITEM'),P('CAL_SAVED'),P('CAL_ACTIVE')
local w_param,h_param,restart_param=P('CAL_W_MM'),P('CAL_H_MM'),P('CAL_RESTART')
local cx,cxn,cy,cyn=P('CAL_CX'),P('CAL_CXN'),P('CAL_CY'),P('CAL_CYN')
local ITEMS,GAP,DELAY,SMIN,SMAX=5,0.15,0.40,0.05,0.25
local base_w,base_h=size.base_w,size.base_h
local built_w,built_h=size.built_w,size.built_h
local half=math.min(built_w,built_h)/2           -- metres per display unit as built
local values={dx=0,dy=0,dz=0,roll=0,pitch=0,yaw=0}
local width,height=built_w,built_h
local item,active,dirty=1,false,false
local clock,press=0,{}
local function log_info(message) if log and log.write then log.write('F15DL',log.INFO,message) end end
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
local function publish()
    for _,k in ipairs(keys) do
        handles[k]:set(values[k])
        shown[k]:set((k=='dx' or k=='dy' or k=='dz') and values[k]*1000 or values[k])
    end
    w_param:set(width*1000);h_param:set(height*1000)
    local ex,ey=width/2/half,height/2/half -- corner marks, display units as built
    cx:set(ex);cxn:set(-ex);cy:set(ey);cyn:set(-ey)
    restart_param:set((math.abs(width-built_w)>1e-5 or math.abs(height-built_h)>1e-5) and 1 or 0)
    item_param:set(item);saved_param:set(dirty and 0 or 1);active_param:set(active and 1 or 0)
end
local function read_table()
    local chunk
    if loadfile then chunk=loadfile(path) end
    if not chunk then
        local ok,t=pcall(dofile,path)
        return ok and t or nil
    end
    if setfenv then setfenv(chunk,{}) end
    local ok,t=pcall(chunk)
    return ok and t or nil
end
function M.load()
    local t=read_table()
    if type(t)~='table' or t.format~=2 then publish();return false end
    for _,k in ipairs(keys) do
        local v=tonumber(t[k])
        if v and v==v then values[k]=clamp(v,-limits[k],limits[k]) end
    end
    local w,h=tonumber(t.width),tonumber(t.height)
    -- Same acceptance rule as geometry.lua, so the page and the device agree on the size.
    if w and h and w==w and h==h and w>=SMIN and w<=SMAX and h>=SMIN and h<=SMAX then width,height=w,h end
    dirty=false;publish()
    log_info(string.format('calibration loaded dx=%.4f dy=%.4f dz=%.4f roll=%.2f pitch=%.2f yaw=%.2f size=%.4fx%.4f',
        values.dx,values.dy,values.dz,values.roll,values.pitch,values.yaw,width,height))
    return true
end
function M.save()
    local file=io.open(path,'w')
    if not file then log_info('calibration save failed: '..path);return false end
    file:write('-- F-15C DL MPCD alignment, written by the CAL page. Offsets are from the\n')
    file:write('-- cockpit-model screen pose; width/height (metres) apply at the next cockpit load.\n')
    local parts={'format=2'}
    for _,k in ipairs(keys) do parts[#parts+1]=string.format('%s=%.6f',k,values[k]) end
    parts[#parts+1]=string.format('width=%.6f',width);parts[#parts+1]=string.format('height=%.6f',height)
    file:write('return {'..table.concat(parts,', ')..'}\n')
    file:close()
    dirty=false;publish()
    log_info('calibration saved')
    return true
end
function M.reset()
    for _,k in ipairs(keys) do values[k]=0 end
    width,height=base_w,base_h
    dirty=true;publish()
end
function M.is_active() return active end
function M.set_active(on)
    if active and not on and dirty then M.save() end
    active=on;press={};publish()
end
function M.next_item() item=item%ITEMS+1;press={};publish() end
-- Direction: 1 left, 2 right, 3 up, 4 down.
local function nudge(direction,scale)
    local function add(k,v) values[k]=clamp(values[k]+v,-limits[k],limits[k]);dirty=true end
    if item==1 then
        local s=.0005*scale
        if direction==1 then add('dx',-s) elseif direction==2 then add('dx',s)
        elseif direction==3 then add('dy',s) else add('dy',-s) end
    elseif item==2 then
        local s=.0005*scale
        if direction==1 then width=clamp(width-s,SMIN,SMAX) elseif direction==2 then width=clamp(width+s,SMIN,SMAX)
        elseif direction==3 then height=clamp(height+s,SMIN,SMAX) else height=clamp(height-s,SMIN,SMAX) end
        dirty=true
    elseif item==3 then
        local s=.0005*scale
        if direction==3 then add('dz',s) elseif direction==4 then add('dz',-s) end
    elseif item==4 then
        local s=.1*scale
        if direction==1 then add('roll',s) elseif direction==2 then add('roll',-s) end
    else
        local s=.2*scale
        if direction==3 then add('pitch',s) elseif direction==4 then add('pitch',-s)
        elseif direction==1 then add('yaw',s) else add('yaw',-s) end
    end
    publish()
end
-- One step per key press ('down' event).
function M.key_down(direction)
    if not active then return end
    local s=press[direction]
    -- A 'pressed' event of the same physical press may arrive first.
    if s and s.by=='pressed' and clock-s.start<=0.06 then s.by='down';s.last=clock;return end
    press[direction]={start=clock,last=clock,rep=clock,by='down'}
    nudge(direction,1)
end
-- Held key ('pressed' events): repeat while they keep arriving.
function M.key_held(direction)
    if not active then return end
    local s=press[direction]
    if not s or clock-s.last>GAP then
        press[direction]={start=clock,last=clock,rep=clock,by='pressed'}
        nudge(direction,1)
        return
    end
    s.last=clock
    local held=clock-s.start
    if held>=DELAY and clock>s.rep then
        s.rep=clock
        nudge(direction,held>1.5 and 4 or 1)
    end
end
function M.tick(dt) clock=clock+dt end
function M.initialize()
    item=1;active=false;press={};clock=0
    for _,k in ipairs(keys) do values[k]=0 end
    width,height=built_w,built_h
    dirty=false
    M.load()
end
return M
end
