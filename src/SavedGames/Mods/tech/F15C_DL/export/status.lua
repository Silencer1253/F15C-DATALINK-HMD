-- Collects one read-only snapshot per 0.1 s for the status section that the
-- cockpit device reads: primary target, type, countermeasures, weapons,
-- bearing/range readouts (magnetic), bullseye, route and radar mode.
-- Sensors are read every cycle; countermeasures, payload, route, magnetic
-- variation and the own unit record only every 0.5 s (they change slowly).
-- Every line carries the same timestamp.
return function(C,T,missiles,trace)
local lfs=require('lfs')
local M={}
local modes_path=lfs.writedir()..'Logs/F15DL_modes_seen.txt'
local bull_path=lfs.writedir()..'Logs/F15DL_bullseye_v1.txt'
local seen,seen_count={},0
local bull_cache,bull_next=nil,-1
local slow,slow_next={},-1
local weapon_names={}

local function side(v) return v==1 or v==2 end
function M.classify(own_side,target_side,own_group,target_group)
    if side(own_side) and side(target_side) then
        if own_side~=target_side then return 2 end
        if type(own_group)=='string' and own_group~='' and target_group==own_group then return 3 end
        return 1
    end
    return 0
end

-- Raw master/submode strings are logged once each so the radar-mode table
-- can be checked against the real F-15C export values.
local function radar_mode(nav,radar_on)
    local mode=type(nav)=='table' and nav.SystemMode
    local master=type(mode)=='table' and type(mode.master)=='string' and mode.master:upper() or ''
    local sub=type(mode)=='table' and type(mode.submode)=='string' and mode.submode:upper() or ''
    local key=master..'/'..sub
    if not seen[key] and seen_count<64 then
        seen[key]=true;seen_count=seen_count+1
        local f=io.open(modes_path,seen_count==1 and 'w' or 'a')
        if f then f:write(key..'\n');f:close() end
    end
    if radar_on==0 then return 0 elseif radar_on~=1 then return -1 end
    if sub=='RWS' then return 1 elseif sub=='TWS' then return 2 elseif sub=='STT' then return 3
    elseif sub=='VS' then return 4 elseif sub:find('BORE',1,true) then return 5
    elseif sub:find('VERT',1,true) then return 6 elseif sub=='SS' or sub:find('SUPER',1,true) then return 7 end
    return 9
end

-- The primary target among the locked records, in FC3's order. FC3 marks a
-- radar lock with the TWS track bit (flags 0x20; the MiG-29's dump shows it
-- on a single STT lock), not with the STT bit 0x08, so with several
-- TWS-designated targets the flags do not tell the primary. Choice: the only
-- record; the only one with an STT lock bit (0x08/0x10); the only one
-- carrying a launch zone; else the first (FC3 keeps TWS-designated targets
-- in designation order, the primary first). Results: record, list, its
-- launch zone ({target=..., DLZ={RAERO,RPI,RTR,RMIN}}, as the HUD shows it)
-- or nil, its index in the list, and which rule chose it.
local function order(a,b)
    local na,nb=type(a)=='number',type(b)=='number'
    if na and nb then return a<b end
    if na~=nb then return na end
    return tostring(a)<tostring(b)
end
local function primary(locks)
    local list,wrapper,keys={},{},{}
    if type(locks)=='table' then
        for k in pairs(locks) do keys[#keys+1]=k end
        table.sort(keys,order)
        for _,k in ipairs(keys) do local w=locks[k];local t=C.unwrap(w);if t then list[#list+1]=t;wrapper[t]=w end end
    end
    local function zone(t)
        local w=wrapper[t]
        local z=(type(w)=='table' and w~=t and type(w.DLZ)=='table') and w.DLZ or nil
        return (z and C.num(z.RAERO) and z.RAERO>0) and z or nil
    end
    local index,why=nil,'none'
    if #list==1 then index,why=1,'single'
    elseif #list>1 then
        local stt,zoned={},{}
        for i,t in ipairs(list) do
            if C.bit(t.flags,8) or C.bit(t.flags,16) then stt[#stt+1]=i end
            if zone(t) then zoned[#zoned+1]=i end
        end
        if #stt==1 then index,why=stt[1],'STT bit'
        elseif #zoned==1 then index,why=zoned[1],'only launch zone'
        else index,why=1,'first' end
    end
    local p=index and list[index]
    return p,list,p and zone(p) or nil,index,why,zone,function(t) return wrapper[t] end
end

-- Several locked records: what FC3 hands out and which one became the
-- primary, logged when it changes (at most 40 lines, 1 s apart).
local locks_sig,locks_lines,locks_next=nil,0,-1
local function log_locks(ctx,now)
    local list=ctx.lock_list or {}
    if #list<2 and not (locks_sig and locks_sig~='') then return end
    local ids={}
    for i,t in ipairs(list) do ids[i]=tostring(C.num(t.ID) or '?') end
    local sig=#list<2 and '' or (table.concat(ids,',')..'|'..tostring(ctx.primary_index)..'|'..ctx.primary_why)
    if sig==locks_sig or locks_lines>=40 or now<locks_next then return end
    locks_sig,locks_lines,locks_next=sig,locks_lines+1,now+1
    if sig=='' then C.log(log and log.INFO,'locks: '..#list..' record(s) now');return end
    local parts={}
    for i,t in ipairs(list) do
        local z=ctx.zone_of and ctx.zone_of(t)
        parts[#parts+1]=string.format('#%d id %s flags %d zone %s range %.1f NM',i,ids[i],C.num(t.flags,-1),
            z and string.format('%.1f/%.1f NM',z.RAERO/1852,C.num(z.RPI,0)/1852) or '-',C.num(t.distance,-1852)/1852)
    end
    C.log(log and log.INFO,string.format('locks: %s, %d records, primary #%d (%s): %s',ctx.submode or '?',#list,ctx.primary_index or 0,ctx.primary_why,table.concat(parts,' | ')))
end

local function weapons(payload)
    if type(payload)~='table' or type(payload.Stations)~='table' then return nil end
    local n9,n7,n120,sel=0,0,0,0
    local current=C.num(payload.CurrentStation)
    local cur={index=current or 0,name=nil,count=-1}
    for i,station in pairs(payload.Stations) do
        if type(station)=='table' then
            local w=station.weapon;local name
            if type(w)=='table' and type(LoGetNameByType)=='function' then
                local a,b,c,d=w.level1 or w[1],w.level2 or w[2],w.level3 or w[3],w.level4 or w[4]
                local key=tostring(a)..'.'..tostring(b)..'.'..tostring(c)..'.'..tostring(d)
                name=weapon_names[key]
                if name==nil then
                    local ok,v=pcall(LoGetNameByType,a,b,c,d)
                    name=(ok and type(v)=='string') and v:upper() or false
                    weapon_names[key]=name
                end
                name=name or nil
            end
            local count=math.max(0,math.floor(C.num(station.count,0)))
            local family=0
            if name then
                if name:find('AIM%-?120') then family=3
                elseif name:find('AIM%-?7') then family=2
                elseif name:find('AIM%-?9') then family=1 end
            end
            if family==1 then n9=n9+count elseif family==2 then n7=n7+count elseif family==3 then n120=n120+count end
            if current and i==current then
                cur.name,cur.count=name or '?',count
                if count>0 then sel=family end
            end
        end
    end
    local gun=type(payload.Cannon)=='table' and C.num(payload.Cannon.shells) or -1
    -- Variant letter of the selected missile (AIM-120C -> C ...): code 1..9.
    local var=0
    if sel>0 and type(cur.name)=='string' then
        local letter=cur.name:match('AIM%-?120(%a)') or cur.name:match('AIM%-?9(%a)') or cur.name:match('AIM%-?7(%a+)')
        if letter then
            letter=letter:sub(1,1)=='M' and #letter>1 and letter:sub(2,2)=='H' and 'H' or letter:sub(1,1)
            var=({B=1,C=2,D=3,F=4,H=5,L=6,M=7,P=8,X=9})[letter] or 0
        end
    end
    return {n9,n7,n120,gun and math.floor(gun) or -1,sel,var},cur
end

-- The selected station as LoGetPayloadInfo reports it, logged on change (at
-- most 30 lines): checks that CurrentStation indexes Stations.
local station_sig,station_lines=nil,0
local function log_station(cur,sel)
    if not cur or station_lines>=30 then return end
    local sig=cur.index..'|'..tostring(cur.name)..'|'..(cur.count>0 and 1 or 0)
    if sig==station_sig then return end
    station_sig,station_lines=sig,station_lines+1
    C.log(log and log.INFO,string.format('weapon: CurrentStation %d: %s, count %d -> selected family %d (1 AIM-9, 2 AIM-7, 3 AIM-120)',cur.index,cur.name or 'no such station',cur.count,sel))
end

-- Bullseye x/z for one coalition from the GameGUI hook file (re-read every 5 s).
local function bullseye(coalition,now)
    if now>=bull_next or now<bull_next-10 then
        bull_next=now+5;bull_cache=nil
        local f=io.open(bull_path,'r')
        if f then
            local text=f:read('*a') or '';f:close()
            local rx,rz,bx,bz=text:match('^F15BULL1 (%S+) (%S+) (%S+) (%S+)')
            bull_cache={[1]={tonumber(rx),tonumber(rz)},[2]={tonumber(bx),tonumber(bz)}}
        end
    end
    local b=bull_cache and bull_cache[coalition]
    if b and C.num(b[1]) and C.num(b[2]) then return b[1],b[2] end
    return nil
end

local function flat(p) if type(p)=='table' and C.num(p.x) and C.num(p.z) then return p.x,p.z end end

-- Launch zone of the selected missile against the primary target, FC3's own
-- numbers (the HUD's): RAERO maximum aerodynamic range, RPI maximum range
-- with probable intercept, RTR no-escape range, RMIN minimum range, metres;
-- shoot = the sight's LaunchAuthorized; scale = the radar's range setting
-- (sight.scale.distance, metres, 0 unknown), the top of the HUD's range
-- scale. The first zone seen, and a lock held for 10 s without one, are
-- logged once. With the first zone, every field of the zone table, of its
-- lock record's wrapper and of the sight table is logged once too: any other
-- number FC3 hands out there (its HUD's times, for one) shows up in the log.
--   DLZ2 time valid raero rpi rtr rmin shoot scale
local dlz_seen,lock_since,dlz_missing_logged=false,nil,false
local function launch_zone(now,dlz,sight,locked,wrapper)
    local shoot=(type(sight)=='table' and sight.LaunchAuthorized==true) and 1 or 0
    local function m(v) v=C.num(v);return (v and v>=0 and v<1e6) and v or nil end
    local scale=type(sight)=='table' and type(sight.scale)=='table' and m(sight.scale.distance) or 0
    local ra,rp,rt,rm
    if type(dlz)=='table' then ra,rp,rt,rm=m(dlz.RAERO),m(dlz.RPI),m(dlz.RTR),m(dlz.RMIN) end
    if ra and rp and rt and rm and ra>0 then
        if not dlz_seen then
            dlz_seen=true
            C.log(log and log.INFO,string.format('launch zone data present: RAERO %.0f RPI %.0f RTR %.0f RMIN %.0f m, radar range %.0f m',ra,rp,rt,rm,scale))
            C.log(log and log.INFO,'launch zone fields: '..C.fields(dlz)..' | lock record wrapper: '..C.fields(wrapper)..' | sight: '..C.fields(sight))
        end
        return string.format('DLZ2 %.3f 1 %.1f %.1f %.1f %.1f %d %.0f\n',now,ra,rp,rt,rm,shoot,scale)
    end
    if locked then
        lock_since=lock_since or now
        if not dlz_seen and not dlz_missing_logged and now-lock_since>10 then
            dlz_missing_logged=true
            C.log(log and log.INFO,'launch zone: a target has been locked for 10 s without DLZ data in its record')
        end
    else lock_since=nil end
    return string.format('DLZ2 %.3f 0 0 0 0 0 %d %.0f\n',now,shoot,scale)
end
-- Magnetic bearing (deg 0-359) and range (NM) from point a to point b.
local function br(ax,az,bx,bz,decl)
    local dx,dz=bx-ax,bz-az
    local brg=(math.deg(C.atan2(dz,dx)-decl)+360)%360
    return math.floor(brg+.5)%360,math.sqrt(dx*dx+dz*dz)/1852
end

local function route_points(self,route)
    local out={}
    local ox,oz=flat(self.Position);local heading=C.num(self.Heading)
    local gp=type(route)=='table' and route.goto_point
    if not (ox and heading) or type(gp)~='table' then return out end
    local bynum={}
    if type(route.route)=='table' then
        for _,wp in pairs(route.route) do
            if type(wp)=='table' and C.num(wp.this_point_num) then bynum[wp.this_point_num]=wp end
        end
    end
    local wp,guard=gp,0
    while type(wp)=='table' and #out<6 and guard<20 do
        guard=guard+1
        local x,z=flat(wp.world_point)
        if x then
            local dx,dz=x-ox,z-oz
            out[#out+1]={C.wrap180(math.deg(C.atan2(dz,dx)-heading)),math.sqrt(dx*dx+dz*dz)}
        end
        local nxt=C.num(wp.next_point_num)
        if not nxt or nxt<0 then break end
        wp=bynum[nxt]
    end
    return out
end

function M.collect(self,now)
    local ctx={now=now}
    ctx.sensor_allowed=C.safe(LoIsSensorExportAllowed)==true
    ctx.own_allowed=C.safe(LoIsOwnshipExportAllowed)==true
    ctx.object_allowed=C.safe(LoIsObjectExportAllowed)==true
    if ctx.sensor_allowed then
        ctx.scan=C.safe(LoGetTargetInformation)
        ctx.locks=C.safe(LoGetLockedTargetInformation)
        ctx.sight=C.safe(LoGetSightingSystemInfo)
    end
    if ctx.own_allowed then ctx.nav=C.safe(LoGetNavigationInfo) end
    -- Slow data, refreshed every 0.5 s (and at once after a time jump).
    if now>=slow_next or now<slow_next-5 then
        slow_next=now+0.5
        slow={}
        if ctx.own_allowed then
            slow.snares=C.safe(LoGetSnares)
            slow.route=C.safe(LoGetRoute)
            local magnetic=C.num(C.safe(LoGetMagneticYaw))
            local heading=C.num(self.Heading)
            -- declination (true - magnetic); 0 if the magnetic heading is unavailable
            slow.decl=(magnetic and heading) and ((heading-magnetic+math.pi)%(2*math.pi)-math.pi) or 0
        end
        slow.own_id=C.safe(LoGetPlayerPlaneId)
        slow.own_side=C.num(self.CoalitionID)
        slow.own_group=type(self.GroupName)=='string' and self.GroupName or nil
        if (not side(slow.own_side) or not slow.own_group) and ctx.object_allowed and slow.own_id then
            local own_record=C.safe(LoGetObjectById,slow.own_id)
            if type(own_record)=='table' then
                if not side(slow.own_side) then slow.own_side=C.num(own_record.CoalitionID) end
                slow.own_group=slow.own_group or own_record.GroupName
            end
        end
    end
    -- The payload every cycle: launches are seen from its counts.
    ctx.payload=ctx.own_allowed and C.safe(LoGetPayloadInfo) or nil
    ctx.snares,ctx.route=slow.snares,slow.route
    ctx.decl=slow.decl or 0
    ctx.own_id,ctx.own_side,ctx.own_group=slow.own_id,slow.own_side,slow.own_group
    local zone_of,wrapper_of
    ctx.primary,ctx.lock_list,ctx.primary_dlz,ctx.primary_index,ctx.primary_why,zone_of,wrapper_of=primary(ctx.locks)
    ctx.zone_of,ctx.wrapper_of=zone_of,wrapper_of
    local sight=ctx.sight
    ctx.radar_on,ctx.eos_on=-1,-1
    if type(sight)=='table' then
        if type(sight.radar_on)=='boolean' then ctx.radar_on=sight.radar_on and 1 or 0 end
        if type(sight.optical_system_on)=='boolean' then ctx.eos_on=sight.optical_system_on and 1 or 0 end
    end
    ctx.rmode=radar_mode(ctx.nav,ctx.radar_on)
    local sm=type(ctx.nav)=='table' and type(ctx.nav.SystemMode)=='table' and ctx.nav.SystemMode.submode
    ctx.submode=type(sm)=='string' and sm or nil
    ctx.wpn,ctx.station=weapons(ctx.payload)
    ctx.selected=ctx.wpn and ctx.wpn[5] or 0
    -- Several designated targets told apart by nothing but their order: the
    -- one FC3's HUD is on, stepped at each AIM-120 launch (export/missiles.lua).
    if missiles then
        local w=ctx.wpn
        local index=missiles.pointer(ctx,now,w and w[1],w and w[2],w and w[3])
        if index and #ctx.lock_list>=2 and ctx.primary_why=='first' then
            local t=ctx.lock_list[index]
            ctx.primary,ctx.primary_index,ctx.primary_dlz=t,index,ctx.zone_of(t)
            ctx.primary_why=index==1 and 'first' or 'HUD step'
        end
    end
    log_locks(ctx,now)
    return ctx
end

-- The primary target's world object (for coalition, group and type), from the
-- world cache when it is there, otherwise one LoGetObjectById call.
function M.resolve_primary(ctx,lookup)
    if not (ctx.primary and ctx.object_allowed) then return end
    local id=C.num(ctx.primary.ID)
    if not id or id<=0 then return end
    local object=lookup and lookup(id) or nil
    if type(object)~='table' then object=C.safe(LoGetObjectById,id) end
    if type(object)=='table' then ctx.primary_object=object end
end

-- The locked record's fields, logged once per flight (with the course
-- worked out from its velocity), to check the field meanings in FC3.
local record_logged=false
function M.log_record(t,tc)
    if record_logged then return end
    record_logged=true
    local v=type(t.velocity)=='table' and t.velocity or {}
    C.log(log and log.INFO,string.format('locked record fields: %s | velocity %s | course from velocity %.1f deg, course field %.1f deg',
        C.fields(t),C.fields(v),tc and math.deg(tc) or -999,C.num(t.course) and math.deg(t.course) or -999))
end
function M.append(parts,self,now,ctx)
    local function count(t) local n=0;if type(t)=='table' then for _,v in pairs(t) do if type(v)=='table' then n=n+1 end end end;return n end
    local ok=ctx.sensor_allowed and type(ctx.scan)=='table' and type(ctx.locks)=='table'
    local lines={string.format('F15SNS2 %.3f %d %d %d %d %d %d\n',now,ok and 1 or 0,count(ctx.scan),#(ctx.lock_list or {}),ctx.radar_on,ctx.eos_on,ctx.rmode)}
    -- Target block: the primary target (source 1) or, without one, the track
    -- next to the radar cursor (source 2, export/radar.lua). Range, body
    -- azimuth, relative course, altitude, class, closure, ground speed.
    local t=ctx.primary
    local valid,range,az,course,alt,class,closure,gs,source=0,-1,-999,-999,-99999,0,-99999,-1,0
    local tx,tz
    local type_name=''
    if t and C.num(t.distance) and t.distance>=0 then
        valid=1;range=t.distance;source=1
        az=C.num(t.fim) and math.deg(t.fim) or -999
        local heading=C.num(self.Heading)
        -- Target course from its velocity (the record's 'course' field reads
        -- about 90 degrees off the target's heading in FC3: 2.0 flight log),
        -- else the world object's heading, else that field.
        local v=t.velocity
        local vx,vz=type(v)=='table' and C.num(v.x),type(v)=='table' and C.num(v.z)
        local object=ctx.primary_object
        local tc=nil
        if vx and vz and vx*vx+vz*vz>400 then tc=C.atan2(vz,vx)
        elseif type(object)=='table' and C.num(object.Heading) then tc=object.Heading
        else tc=C.num(t.course) end
        if tc and heading then course=C.wrap180(math.deg(tc-heading)) end
        M.log_record(t,tc)
        local p=type(t.position)=='table' and t.position.p
        if type(p)=='table' and C.num(p.y) then alt=p.y end
        tx,tz=flat(p)
        if not tx and type(object)=='table' then tx,tz=flat(object.Position) end
        class=M.classify(ctx.own_side,type(object)=='table' and C.num(object.CoalitionID) or C.num(t.CoalitionID),ctx.own_group,type(object)=='table' and object.GroupName or nil)
        closure=C.num(t.convergence_velocity,-99999)
        local v=t.velocity
        if type(v)=='table' and C.num(v.x) and C.num(v.z) then gs=math.sqrt(v.x*v.x+v.z*v.z)*1.943844 end
        type_name=T.resolve(t,ctx.primary_object,LoGetNameByType)
    elseif ctx.hook then
        local row=ctx.hook.row
        local ref=type(row.ref)=='table' and row.ref or {}
        local object,record=ref.object,ref.record
        -- A world track the radar also sees: its radar record has the velocity.
        if not record and type(ctx.scan)=='table' and C.num(row[1]) then
            for _,w in pairs(ctx.scan) do
                local r=C.unwrap(w)
                if r and C.num(r.ID)==row[1] then record=r;break end
            end
        end
        valid,source=1,2
        range=ctx.hook.slant;az=math.rad(row[3]);course=row[6];alt=row[5]
        class=(row[2]>=0 and row[2]<=3) and row[2] or 0
        local p=nil
        if type(object)=='table' then p=object.Position
        elseif type(record)=='table' and type(record.position)=='table' then p=record.position.p end
        tx,tz=flat(p)
        local vx,vz
        if type(record)=='table' and type(record.velocity)=='table' then
            vx,vz=C.num(record.velocity.x),C.num(record.velocity.z)
            closure=C.num(record.convergence_velocity,-99999)
        end
        if not (vx and vz) and type(ctx.velocity)=='function' and C.num(row[1]) then
            local wx,_,wz=ctx.velocity(row[1]);vx,vz=C.num(wx),C.num(wz)
        end
        if vx and vz then gs=math.sqrt(vx*vx+vz*vz)*1.943844 end
        type_name=T.resolve(object or record,object,LoGetNameByType)
    end
    lines[#lines+1]=string.format('TGT1 %.3f %d %.1f %.4f %.3f %.1f %d %.1f %.1f %d\n',now,valid,range,az,course,alt,class,closure,gs,source)
    if trace and source==1 then
        local aspect=nil
        if az>-900 and course>-900 then local th=C.wrap180(az+180-course);aspect=180-math.abs(th) end
        local sight=ctx.sight
        trace.row(now,self,ctx,{range=range,closure=closure,gs=gs,aspect=aspect,dlz=ctx.primary_dlz,
            scale=type(sight)=='table' and type(sight.scale)=='table' and sight.scale.distance or nil,
            shoot=(type(sight)=='table' and sight.LaunchAuthorized==true) and 1 or 0})
    end
    lines[#lines+1]=T.encode(now,type_name)
    lines[#lines+1]=launch_zone(now,source==1 and ctx.primary_dlz or nil,ctx.sight,source==1,
        source==1 and ctx.wrapper_of and ctx.wrapper_of(t) or nil)
    local snares=ctx.snares
    local function cm(v) v=C.num(v,-1);return (v>=0 and v<=99999 and v==math.floor(v)) and v or -1 end
    lines[#lines+1]=string.format('CM1 %.3f %d %d\n',now,type(snares)=='table' and cm(snares.chaff) or -1,type(snares)=='table' and cm(snares.flare) or -1)
    local w,cur=ctx.wpn,ctx.station
    if w then log_station(cur,w[5]) end
    if w then lines[#lines+1]=string.format('WPN1 %.3f 1 %d %d %d %d %d %d\n',now,w[1],w[2],w[3],w[4],w[5],w[6])
    else lines[#lines+1]=string.format('WPN1 %.3f 0 0 0 0 -1 0 0\n',now) end
    -- Timers (export/missiles.lua), seconds, -1 none: time of flight for a
    -- launch now at the current target; earliest missile at it: time to
    -- impact and, for AIM-120 before its seeker goes active, time to active.
    lines[#lines+1]=string.format('TOF1 %.3f %.1f %.1f %.1f %d\n',now,ctx.pre_tof or -1,ctx.cur_tgo or -1,ctx.cur_tta or -1,ctx.in_flight or 0)
    -- Bearing/range readouts, magnetic: ownship->target, bullseye->ownship, bullseye->target.
    local ox,oz=flat(self.Position)
    local bx,bz=bullseye(ctx.own_side,now)
    local r={0,0,0,0,0,0,0,0,0}
    if ox and tx then r[1]=1;r[2],r[3]=br(ox,oz,tx,tz,ctx.decl) end
    if ox and bx then r[4]=1;r[5],r[6]=br(bx,bz,ox,oz,ctx.decl) end
    if bx and tx then r[7]=1;r[8],r[9]=br(bx,bz,tx,tz,ctx.decl) end
    lines[#lines+1]=string.format('BR1 %.3f %d %d %.1f %d %d %.1f %d %d %.1f\n',now,unpack(r))
    -- Bullseye symbol position relative to the nose.
    local heading=C.num(self.Heading)
    if ox and bx and heading then
        local dx,dz=bx-ox,bz-oz
        lines[#lines+1]=string.format('BUL1 %.3f 1 %.3f %.1f\n',now,C.wrap180(math.deg(C.atan2(dz,dx)-heading)),math.sqrt(dx*dx+dz*dz))
    else lines[#lines+1]=string.format('BUL1 %.3f 0 0 0\n',now) end
    -- Route: current steerpoint first, then up to five following points.
    local points=route_points(self,ctx.route)
    local rte={string.format('RTE1 %.3f %d',now,#points)}
    for _,p in ipairs(points) do rte[#rte+1]=string.format('%.3f %.1f',p[1],p[2]) end
    lines[#lines+1]=table.concat(rte,' ')..'\n'
    lines[#lines+1]=string.format('END %.3f\n',now)
    for _,line in ipairs(lines) do parts[#parts+1]=line end
end
return M
end
