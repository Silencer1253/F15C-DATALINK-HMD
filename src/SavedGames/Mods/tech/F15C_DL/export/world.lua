-- World picture (aircraft, ships, air-defence sites) without asking the
-- export API for the full object list every cycle. LoGetWorldObjects builds
-- a table for every unit in the mission, which in busy multiplayer missions
-- (thousands of ground units) is the expensive part of the whole export.
--  * Full scan only every 1-20 s, the interval scaled to the measured cost of
--    the last scan (about 0.4 % of the time on average; export_user.lua can
--    set a longer minimum or switch the scan off). The returned list is
--    sorted out over the following frames (1000 objects per frame), so the
--    frame of the scan carries only the API call itself.
--  * Between scans the aircraft and ships nearest to ownship are refreshed
--    with LoGetObjectById: the nearest 40 at 5 Hz, the next 80 about once a
--    second; a radar contact that is not known yet is looked up at once.
--  * Air-defence sites are rebuilt at each scan. Every 2 s they are ordered by
--    distance to their ring edge: the nearest 60 are handed out for the
--    threat rows (placed every cycle) and the emitters of the nearest 16 are
--    re-checked.
return function(C,match,options,user)
local M={}
user=type(user)=='table' and user or {}
local scan_min=tonumber(user.scan_min)
if scan_min then scan_min=math.max(1,math.min(60,scan_min)) end
local clock=(os and os.clock) or function() return 0 end
local BATCH,REFRESH_N,NEAR_N,RADAR_SITES=1000,120,40,16
local rotation=0
local air,dist={},{}            -- id -> latest object, id -> last distance (m)
local sites={}                  -- current air-defence sites
local nearest={}                -- the sites nearest to ownship (ring edge), re-sorted every 2 s
local numbers={}                -- own flight positions
local skip={}                   -- radar contact id -> time before which it is not looked up again (not an aircraft)
local job=nil                   -- scan being sorted out
local next_scan,next_refresh,next_radar=0,0,0
local interval=1
local stats={scans=0,objects=0,api_ms=0,sort_ms=0,max_api_ms=0,interval=0}
M.stats=stats
local function level(t,k,i) return type(t)=='table' and (t[k] or t[i]) or nil end
local function is_air(obj)
    local t=obj.Type;local l1=level(t,'level1',1)
    if l1==1 then local l2=level(t,'level2',2);return l2==1 or l2==2 end
    return l1==3
end
local active=false
function M.reset()
    air,dist,sites,nearest,numbers,skip,job={}, {}, {}, {}, {}, {}, nil
    next_scan,next_refresh,next_radar,interval=0,0,0,1
    active=false
end
local function finish(j)
    air=j.air
    for id in pairs(dist) do if not air[id] then dist[id]=nil end end
    local list={}
    for _,site in pairs(j.sites) do
        if site.n>0 then site.x=site.x/site.n;site.z=site.z/site.n;list[#list+1]=site end
    end
    sites=list
    next_radar=0 -- order the new sites at the next cycle
    table.sort(j.members)
    local n={};for i,id in ipairs(j.members) do n[id]=i end
    numbers=n
end
-- Sort out up to BATCH objects of the pending scan.
local function work()
    local j=job
    if not j then return end
    local t0=clock()
    local list,key,done=j.list,j.key,0
    local own_side,own_group=j.own_side,j.own_group
    while done<BATCH do
        local obj
        key,obj=next(list,key)
        if key==nil then break end
        done=done+1
        local id=C.num(key) or tonumber(key)
        if id and type(obj)=='table' then
            local t=obj.Type;local l1=level(t,'level1',1)
            local side=C.num(obj.CoalitionID)
            if is_air(obj) then j.air[id]=obj end
            if own_group and obj.GroupName==own_group and side==own_side and l1==1 then j.members[#j.members+1]=id end
            if (l1==2 or l1==3) and (side==1 or side==2) and side~=own_side then
                local hit=match(obj.Name)
                local pos=obj.Position
                if hit and options[hit.system.kind] and type(pos)=='table' and C.num(pos.x) and C.num(pos.z) then
                    local skey=tostring(obj.GroupName or id)..'|'..hit.system.code
                    local site=j.sites[skey]
                    if not site then site={system=hit.system,n=0,x=0,z=0,radars={},flag_seen=false,emitting=false};j.sites[skey]=site end
                    local role=hit.role
                    if role~='tr' then site.n=site.n+1;site.x=site.x+pos.x;site.z=site.z+pos.z end
                    if role~='ln' and role~='ir' then
                        site.radars[#site.radars+1]=id
                        local flags=obj.Flags
                        if type(flags)=='table' and type(flags.RadarActive)=='boolean' then
                            site.flag_seen=true
                            if flags.RadarActive then site.emitting=true end
                        end
                    end
                end
            end
        end
    end
    j.key=key
    stats.sort_ms=stats.sort_ms+(clock()-t0)*1000
    if key==nil then job=nil;finish(j) end
end
M.work=work
-- One full scan; the result is sorted out by work() over the next frames.
local function scan(now,ctx)
    local t0=clock()
    local list=C.safe(LoGetWorldObjects,'units')
    local cost=clock()-t0
    stats.scans=stats.scans+1
    stats.api_ms=stats.api_ms+cost*1000
    if cost*1000>stats.max_api_ms then stats.max_api_ms=cost*1000 end
    if type(list)~='table' then
        job=nil;air={};sites={};nearest={};numbers={}
        next_scan=now+1 -- no list this time: try again in a second, not every cycle
        return false
    end
    local n=0;for _ in pairs(list) do n=n+1 end
    stats.objects=n
    -- Interval: 250 x the scan cost plus 0.4 ms per object, between 1 and 20 s
    -- (at least 3 s above 1500 objects; at least scan_min when the user set one).
    -- The scan frame is the one longer frame left, so the bigger it is the rarer.
    interval=math.max(scan_min or 0,n>1500 and 3 or 1,math.min(20,cost*250+n*0.0004))
    stats.interval=interval
    next_scan=now+interval
    job={list=list,key=nil,air={},sites={},members={},own_side=ctx.own_side,own_group=ctx.own_group}
    if n<=BATCH then work() end -- small missions: done at once
    return true
end
local function distance_to(own,obj)
    local p=type(obj)=='table' and obj.Position
    if type(p)~='table' or not C.num(p.x) or not C.num(p.z) then return nil end
    local dx,dz=p.x-own.x,p.z-own.z
    return math.sqrt(dx*dx+dz*dz)
end
-- Refresh the nearest known aircraft/ships with LoGetObjectById.
local function refresh(own)
    local ids={}
    for id in pairs(air) do ids[#ids+1]=id end
    table.sort(ids,function(a,b) return (dist[a] or 1e12)<(dist[b] or 1e12) end)
    local function get(id)
        local obj=C.safe(LoGetObjectById,id)
        if type(obj)=='table' and is_air(obj) then air[id]=obj else air[id]=nil;dist[id]=nil end
    end
    local near=math.min(#ids,NEAR_N)
    for i=1,near do get(ids[i]) end
    -- The next ones in turn, a fifth per refresh: each about once a second.
    local rest=math.min(#ids,REFRESH_N)-near
    for _=1,math.ceil(rest/5) do
        rotation=rotation%rest+1
        get(ids[near+rotation])
    end
    for id,obj in pairs(air) do dist[id]=distance_to(own,obj) end
end
-- Re-check the emitters of the nearest sites.
local function radars(own)
    local order={}
    for i,site in ipairs(sites) do
        local dx,dz=site.x-own.x,site.z-own.z
        order[#order+1]={site,math.sqrt(dx*dx+dz*dz)-(site.system.range or 0)}
    end
    table.sort(order,function(a,b) return a[2]<b[2] end)
    local list={}
    for i=1,math.min(#order,60) do list[i]=order[i][1] end
    nearest=list
    for i=1,math.min(#order,RADAR_SITES) do
        local site=order[i][1]
        local alive,flag_seen,emitting={},false,false
        for _,id in ipairs(site.radars) do
            local obj=C.safe(LoGetObjectById,id)
            if type(obj)=='table' then
                alive[#alive+1]=id
                local flags=obj.Flags
                if type(flags)=='table' and type(flags.RadarActive)=='boolean' then
                    flag_seen=true;if flags.RadarActive then emitting=true end
                end
            end
        end
        site.radars,site.flag_seen,site.emitting=alive,flag_seen,emitting
    end
end
-- Called once per export cycle (10 Hz) with the collected context.
function M.update(self,now,ctx)
    local own=self.Position
    if not ctx.object_allowed or type(own)~='table' or not C.num(own.x) or not C.num(own.z) then
        if active then M.reset() end
        ctx.world=false;return
    end
    active=true
    if now>=next_scan and not job then scan(now,ctx)
    elseif not job then
        if now>=next_refresh then next_refresh=now+0.2;refresh(own) end
        if now>=next_radar then next_radar=now+2;radars(own) end
    end
    -- Aircraft on the own radar that are not known yet (spawned since the last scan).
    if type(ctx.scan)=='table' then
        local added=0
        for _,w in pairs(ctx.scan) do
            local t=C.unwrap(w);local id=t and C.num(t.ID)
            if id and id>0 and not air[id] and added<10 and not (skip[id] and now<skip[id]) then
                added=added+1
                local obj=C.safe(LoGetObjectById,id)
                if type(obj)=='table' and is_air(obj) then air[id]=obj;dist[id]=distance_to(own,obj);skip[id]=nil
                else skip[id]=now+5 end
            end
        end
    end
    ctx.world=true
    ctx.air,ctx.sites,ctx.numbers=air,nearest,numbers
end
function M.object(id) return air[id] end
return M
end
