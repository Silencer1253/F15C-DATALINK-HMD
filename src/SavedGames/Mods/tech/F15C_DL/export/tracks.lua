-- Air tracks (and ships) around ownship, nearest first. WORLD source uses the
-- world cache (export/world.lua: objects the server allows to export, a
-- simulated Link-16 picture); SENSOR source falls back to the aircraft's own
-- radar contacts.
-- Row: id class bearing_deg distance_m alt_m rel_course_deg lock radar number
--   class 0 unknown, 1 friendly, 2 hostile, 3 own flight member,
--         4 friendly ship, 5 hostile ship
--   lock 1 primary target, 2 other locked / TWS record
--   radar 1 = also seen by ownship radar (drawn solid; datalink-only is dotted)
--   number = flight position (1-n, ordered by object id) for flight members
-- At most MAX_ROWS rows (nearest first): the page shows 96 at a time.
-- M.build fills ctx.track_rows (each row also keeps .ref, the world object
-- or radar record it came from, for the radar cursor's nearest track) and
-- ctx.track_source; M.append writes them.
return function(C,classify)
local M={}
local MAX_ROWS=160
function M.build(self,now,ctx)
    local own_id=ctx.own_id
    local heading=C.num(self.Heading) or 0
    local own=self.Position
    local global=ctx.world==true and type(own)=='table' and C.num(own.x) and C.num(own.z) and true or false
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
    local function add(id,cls,bearing,distance,alt,course,lock,radar,key,ref)
        if not C.num(distance) or distance<0 or not C.num(bearing) then return end
        local existing=bykey[key]
        if existing then
            if lock==1 or (lock==2 and existing[7]==0) then existing[7]=lock end
            if radar==1 then existing[8]=1 end
            return
        end
        local row={id,cls,C.wrap180(bearing),distance,C.num(alt) or -99999,C.num(course) or -999,lock or 0,radar or 0,cls==3 and (numbers[id] or 0) or 0}
        row.ref,row.key=ref,key
        rows[#rows+1]=row;bykey[key]=row
    end
    if global then
        for id,obj in pairs(ctx.air or {}) do
            local t=obj.Type
            local level1=type(t)=='table' and (t.level1 or t[1])
            local pos=obj.Position
            if id~=own_id and type(pos)=='table' and C.num(pos.x) and C.num(pos.z) then
                local cls=classify(ctx.own_side,C.num(obj.CoalitionID),ctx.own_group,obj.GroupName)
                local alt=pos.y
                if level1==3 then cls=(cls==1 or cls==3) and 4 or (cls==2 and 5 or -1);alt=-99999 end
                if cls>=0 then
                    local dx,dz=pos.x-own.x,pos.z-own.z
                    local course=C.num(obj.Heading) and C.wrap180(math.deg(obj.Heading-heading)) or -999
                    add(id,cls,math.deg(C.atan2(dz,dx)-heading),math.sqrt(dx*dx+dz*dz),alt,course,
                        locked[id] or 0,radar_seen[id] and 1 or 0,tostring(id),{object=obj})
                end
            end
        end
    end
    -- Sensor contacts: all of them without WORLD data, locked ones always
    -- (an ID already present from WORLD data is only flagged, not duplicated).
    local synthetic=-1
    local function sensor_list(list,is_lock_list)
        if type(list)~='table' then return end
        for _,w in pairs(list) do
            local t=C.unwrap(w)
            if t and C.num(t.distance) and C.num(t.fim) then
                local id=C.num(t.ID);local key
                if id and id>0 then key=tostring(id)
                else key=string.format('S:%.1f:%.4f',t.distance,t.fim);id=synthetic;synthetic=synthetic-1 end
                local p=type(t.position)=='table' and t.position.p
                -- course from the record's velocity (its 'course' field reads
                -- about 90 degrees off in FC3), else that field
                local v=t.velocity
                local vx,vz=type(v)=='table' and C.num(v.x),type(v)=='table' and C.num(v.z)
                local tc=(vx and vz and vx*vx+vz*vz>400) and C.atan2(vz,vx) or C.num(t.course)
                local course=tc and C.wrap180(math.deg(tc-heading)) or -999
                local lock=(t==ctx.primary and 1) or locked[id] or (is_lock_list and 2 or 0)
                add(id,classify(ctx.own_side,C.num(t.CoalitionID),nil,nil),math.deg(t.fim),t.distance,
                    type(p)=='table' and p.y or nil,course,lock,1,key,{record=t})
            end
        end
    end
    if not global then sensor_list(ctx.scan,false) end
    sensor_list(ctx.locks,true)
    table.sort(rows,function(a,b) if a[4]~=b[4] then return a[4]<b[4] end return a[1]<b[1] end)
    -- Keep the nearest rows; locked tracks are always kept.
    if #rows>MAX_ROWS then
        local kept={}
        for i,row in ipairs(rows) do if i<=MAX_ROWS or row[7]>0 then kept[#kept+1]=row end end
        rows=kept
    end
    -- Source: 1 WORLD, 0 own SENSOR, 2 nothing exportable.
    ctx.track_rows=rows
    ctx.track_source=global and 1 or (ctx.sensor_allowed and 0 or 2)
end
function M.append(parts,self,now,ctx)
    local rows=ctx.track_rows or {}
    parts[#parts+1]=string.format('F15TRK2 %.3f %d %d\n',now,ctx.track_source or 2,#rows)
    for _,row in ipairs(rows) do
        parts[#parts+1]=string.format('%.0f %d %.3f %.1f %.1f %.2f %d %d %d\n',row[1],row[2],row[3],row[4],row[5],row[6],row[7],row[8],row[9])
    end
    parts[#parts+1]=string.format('END %.3f\n',now)
end
return M
end
