-- HMD contact section (@M), built every export cycle (10 Hz) from the same
-- picture as the tracks section: the world cache when the server allows
-- object export, otherwise the aircraft's own radar contacts; locked radar
-- tracks always. Positions are relative to ownship and carry the relative
-- velocity, so the cockpit moves each contact on to the frame it draws.
-- Header: F15HMD1 time source rows g
--   source 1 world, 0 own sensors, 2 nothing exportable; g = load factor (G)
-- Row: id class lock radar number rx ry rz vx vy vz alt tgo active
--   r  target minus ownship position, m, world frame (x north, y up, z east)
--   v  target minus ownship velocity, m/s (world objects: from their last
--      two positions; unknown = target taken as stationary)
--   class 0 unknown, 1 friendly, 2 hostile, 3 own flight member
--   lock 1 primary target (radar track position), 2 other locked / TWS
--   radar 1 = seen by ownship radar (solid), 0 = datalink only (dotted)
--   number = flight position of a flight member; alt = altitude, m
--   tgo = estimated seconds to impact of our earliest missile at it (-1
--   none, -2 in flight without a time), active = 1 once that AIM-120's
--   seeker is estimated active
-- At most 48 rows: locked tracks and targets of our missiles first, then the
-- nearest within 80 NM (flight members within 160 NM). Ships and ground
-- units stay SIT-only.
return function(C,classify)
local M={}
local MAX_ROWS,RANGE,FLIGHT_RANGE=48,80*1852,160*1852
local motion={}        -- world object id -> last distinct record and velocity
local own_last=nil
local next_prune=0

local function level(t,k,i) return type(t)=='table' and (t[k] or t[i]) or nil end
local function vec(t)
    if type(t)~='table' then return nil end
    local x,y,z=C.num(t.x),C.num(t.y),C.num(t.z)
    if x and y and z then return x,y,z end
end

-- Own velocity: LoGetVectorVelocity, otherwise from successive positions.
local function own_velocity(self,now)
    local vx,vy,vz=vec(C.safe(LoGetVectorVelocity))
    local px,py,pz=vec(self.Position)
    if not vx and own_last and px then
        local dt=now-own_last.t
        if dt>0.01 and dt<2 then vx,vy,vz=(px-own_last.x)/dt,(py-own_last.y)/dt,(pz-own_last.z)/dt end
    end
    if px then own_last={t=now,x=px,y=py,z=pz} end
    return vx or 0,vy or 0,vz or 0
end

-- A world object's position carried on to 'now'. LoGetObjectById and the
-- world scan return a new table for every fresh record, so a new table is a
-- new sample; the velocity comes from the last two samples.
local function carried(id,obj,now)
    local x,y,z=vec(obj.Position)
    if not x then return nil end
    local m=motion[id]
    if not m then m={};motion[id]=m end
    m.seen=now
    if m.obj~=obj then
        if m.t and now>m.t then
            local dt=now-m.t
            if dt>=0.05 and dt<=6 then
                local vx,vy,vz=(x-m.x)/dt,(y-m.y)/dt,(z-m.z)/dt
                if vx*vx+vy*vy+vz*vz<1500*1500 then
                    if m.v then vx,vy,vz=0.5*(vx+m.vx),0.5*(vy+m.vy),0.5*(vz+m.vz) end
                    m.vx,m.vy,m.vz,m.v=vx,vy,vz,true
                end
            end
        end
        m.obj,m.t,m.x,m.y,m.z=obj,now,x,y,z
    end
    if not m.v then return m.x,m.y,m.z end
    local dt=math.max(0,math.min(5,now-m.t))
    return m.x+m.vx*dt,m.y+m.vy*dt,m.z+m.vz*dt,m.vx,m.vy,m.vz
end

function M.reset() motion,own_last,next_prune={},nil,0 end
-- Velocity of a world object (m/s, world frame) from its last two distinct
-- records, as estimated for the HMD contacts; nil while unknown.
function M.velocity(id)
    local m=motion[id]
    if m and m.v then return m.vx,m.vy,m.vz end
end

function M.append(parts,self,now,ctx)
    local g=C.safe(LoGetAccelerationUnits)
    g=type(g)=='table' and C.num(g.y) or -99
    local ox,oy,oz=vec(self.Position)
    if not ox then
        parts[#parts+1]=string.format('F15HMD1 %.3f 2 0 %.2f\nEND %.3f\n',now,g,now)
        return
    end
    local ovx,ovy,ovz=own_velocity(self,now)
    local radar_seen={}
    if type(ctx.scan)=='table' then
        for _,w in pairs(ctx.scan) do local t=C.unwrap(w);if t and C.num(t.ID) then radar_seen[t.ID]=true end end
    end
    local locked={}
    for _,t in ipairs(ctx.lock_list or {}) do if C.num(t.ID) and t.ID>0 then locked[t.ID]=2;radar_seen[t.ID]=true end end
    local primary_id=ctx.primary and C.num(ctx.primary.ID)
    if primary_id and primary_id>0 then locked[primary_id]=1 end
    local numbers=ctx.numbers or {}
    local rows,bykey={},{}
    -- radar_pos: a locked radar record, whose position wins over a world one
    -- (the HUD TD box is drawn on the radar track as well).
    local function add(key,id,cls,lock,radar,x,y,z,vx,vy,vz,radar_pos)
        local row=bykey[key]
        if row then
            if lock==1 or (lock==2 and row.lock==0) then row.lock=lock end
            if radar==1 then row.radar=1 end
            if row.cls==0 and cls~=0 then row.cls=cls end
            if not radar_pos then return row end
        else
            row={id=id,cls=cls,lock=lock,radar=radar,num=0}
            rows[#rows+1]=row;bykey[key]=row
        end
        local rx,ry,rz=x-ox,y-oy,z-oz
        row.rx,row.ry,row.rz,row.alt=rx,ry,rz,y
        row.vx,row.vy,row.vz=(vx or 0)-ovx,(vy or 0)-ovy,(vz or 0)-ovz
        row.d=math.sqrt(rx*rx+ry*ry+rz*rz)
        return row
    end
    if ctx.world==true then
        for id,obj in pairs(ctx.air or {}) do
            if id~=ctx.own_id and type(obj)=='table' and level(obj.Type,'level1',1)~=3 then
                local x,y,z,vx,vy,vz=carried(id,obj,now)
                if x then
                    local cls=classify(ctx.own_side,C.num(obj.CoalitionID),ctx.own_group,obj.GroupName)
                    local row=add(tostring(id),id,cls,locked[id] or 0,radar_seen[id] and 1 or 0,x,y,z,vx,vy,vz,false)
                    if cls==3 then row.num=numbers[id] or 0 end
                end
            end
        end
    end
    local synthetic=-1
    local function sensor_list(list,is_lock_list)
        if type(list)~='table' then return end
        for _,w in pairs(list) do
            local t=C.unwrap(w)
            local x,y,z=vec(t and type(t.position)=='table' and t.position.p)
            if x then
                local id=C.num(t.ID);local key
                if id and id>0 then key=tostring(id)
                else key=string.format('S:%.0f:%.0f',x,z);id=synthetic;synthetic=synthetic-1 end
                local lock=(t==ctx.primary and 1) or locked[id] or (is_lock_list and 2 or 0)
                local object=ctx.world==true and ctx.air and ctx.air[id] or nil
                local cls=classify(ctx.own_side,type(object)=='table' and C.num(object.CoalitionID) or C.num(t.CoalitionID),
                    ctx.own_group,type(object)=='table' and object.GroupName or nil)
                local vx,vy,vz=vec(t.velocity)
                add(key,id,cls,lock,1,x,y,z,vx,vy,vz,lock>0)
            end
        end
    end
    if ctx.world~=true then sensor_list(ctx.scan,false) end
    sensor_list(ctx.locks,true)
    -- Locked tracks first, then the nearest in range.
    local list={}
    local tgo=ctx.tgo or {}
    for _,row in ipairs(rows) do
        local e=tgo[row.id]
        row.tgo,row.act=e and e.tgo or -1,(e and e.active) and 1 or 0
        if row.lock>0 or row.tgo~=-1 or row.d<=(row.cls==3 and FLIGHT_RANGE or RANGE) then list[#list+1]=row end
    end
    table.sort(list,function(a,b)
        local la,lb=(a.lock>0 or a.tgo~=-1) and 1 or 0,(b.lock>0 or b.tgo~=-1) and 1 or 0
        if la~=lb then return la>lb end
        if a.d~=b.d then return a.d<b.d end
        return a.id<b.id
    end)
    local n=math.min(#list,MAX_ROWS)
    local source=ctx.world==true and 1 or (ctx.sensor_allowed and 0 or 2)
    parts[#parts+1]=string.format('F15HMD1 %.3f %d %d %.2f\n',now,source,n,g)
    for i=1,n do
        local r=list[i]
        parts[#parts+1]=string.format('%.0f %d %d %d %d %.1f %.1f %.1f %.2f %.2f %.2f %.0f %.1f %d\n',
            r.id,r.cls,r.lock,r.radar,r.num,r.rx,r.ry,r.rz,r.vx,r.vy,r.vz,r.alt,r.tgo,r.act)
    end
    parts[#parts+1]=string.format('END %.3f\n',now)
    -- Forget objects not seen for 30 s.
    if now>=next_prune or now<next_prune-60 then
        next_prune=now+5
        for id,m in pairs(motion) do if now-m.seen>30 or now<m.seen then motion[id]=nil end end
    end
end
return M
end
