-- The HUD's current target and our missiles in flight, followed from what
-- the export API gives (it lists no guided missile: ED's Export.lua says
-- LoGetWorldObjects('ballistic') holds unguided munitions only).
--  * Launches: the payload count of AIM-9 / AIM-7 / AIM-120 going down.
--  * Current target: FC3 keeps the TWS-designated targets in designation
--    order (LoGetLockedTargetInformation, every record with the same flags)
--    and after each AIM-120 launch steps the HUD target - TD box, launch
--    zone, timers - to the next one, after the last back to the first. The
--    list keeps its order, so the step is followed here at each launch.
--  * Flyout, per missile: from the launch point toward the predicted
--    intercept, boost to burnout then a coast whose drag grows with the
--    square of speed. The drag of each shot is set at launch from FC3's own
--    maximum range for it (RAERO): flown against that range with the same
--    closure, the model arrives at its end speed. Without RAERO a fixed drag
--    scaled with air density is used. Time to impact (and for AIM-120 time
--    to active) is solved each 0.5 s against the target's present motion.
-- Estimates: logged at launch and at the end of each missile, with the time
-- a target vanished from the world list, to compare with FC3's own timers.
-- A missile with no intercept in the estimate (fired beyond RAERO, target
-- turned away) stays in flight without a time (-2) until it finds one again,
-- its target goes, or its longest flight time passes.
return function(C)
local M={}
-- tb burn s, dv speed gained m/s, c0 drag 1/m at sea level, vend end speed
-- at maximum range m/s, act seeker active range m, tmax longest flight s.
local MODELS={
    [3]={tb=7.0,dv=850,c0=1.0e-4,vend=350,act=18520,tmax=120},
    [2]={tb=4.5,dv=800,c0=1.2e-4,vend=350,tmax=90},
    [1]={tb=5.0,dv=650,c0=2.2e-4,vend=300,tmax=60},
}
local NAMES={[1]='AIM-9',[2]='AIM-7',[3]='AIM-120'}
M.MODELS=MODELS

local function rho(h)
    h=math.max(-500,math.min(30000,h or 0))
    if h<11000 then return (1-2.25577e-5*h)^4.25588 end
    return 0.29708*math.exp(-(h-11000)/6341.6)
end
local function speed(m,s)
    if s<m.tb then return m.v0+m.dv*s/m.tb end
    return 1/(1/m.vb+m.c*(s-m.tb))
end
local function dist(m,s)
    if s<=0 then return 0 end
    if s<m.tb then return m.v0*s+m.dv*s*s/(2*m.tb) end
    return m.xb+math.log(1+m.c*m.vb*(s-m.tb))/m.c
end
M.speed,M.dist=speed,dist

-- A missile model for a launch at speed v0 (m/s). Drag from RAERO when given:
-- the end speed is reached exactly at RAERO against a target closing at vc
-- (m/s, positive toward the launcher); otherwise c0 x density at height h.
local function model(fam,v0,h,raero,vc)
    local P=MODELS[fam]
    local m={fam=fam,tb=P.tb,dv=P.dv,act=P.act,tmax=P.tmax,v0=math.max(100,v0)}
    m.vb=m.v0+m.dv
    m.xb=m.v0*m.tb+m.dv*m.tb/2
    local vend=math.min(P.vend,m.vb*0.8)
    local c=nil
    if raero and raero>m.xb+2000 then
        local L,K=math.log(m.vb/vend),1/vend-1/m.vb
        local den=raero-m.xb-vc*m.tb
        if den>1000 then c=(L+vc*K)/den end
        if c and (c<2e-6 or c>2e-3) then c=nil end
        m.from_raero=c~=nil
    end
    m.c=c or P.c0*rho(h)
    -- FC3 says RAERO is within reach, so a shot inside it is never given up
    -- for the fixed flight-time cap: long shots high and fast take this model
    -- longer than tmax to reach RAERO (75 NM at 45,000 ft and Mach 1.6: no
    -- time from 63 NM on with 120 s). The cap becomes the flight to RAERO
    -- plus 3 s (about 1 NM past it), at most 240 s.
    if m.from_raero then
        local t_end=m.tb+(1/vend-1/m.vb)/m.c
        m.tmax=math.min(240,math.max(P.tmax,t_end+3))
    end
    return m
end
M.model=model

-- First tau >= 0 at which the missile, s seconds after launch at p and flying
-- straight on, has covered the distance to the target's position at that
-- time less 'margin'. nil: it does not get there before tmax.
local function solve(m,s,px,py,pz,tx,ty,tz,vx,vy,vz,margin,hint)
    local base=dist(m,s)
    local function f(tau)
        local dx,dy,dz=tx+vx*tau-px,ty+vy*tau-py,tz+vz*tau-pz
        return dist(m,s+tau)-base-(math.sqrt(dx*dx+dy*dy+dz*dz)-margin)
    end
    if f(0)>=0 then return 0 end
    local limit=m.tmax-s
    if limit<=0 then return nil end
    local lo,hi
    if hint and hint>1.6 and hint+1.5<limit then
        local a,b=hint-1.5,hint+1.5
        if f(a)<0 and f(b)>=0 then lo,hi=a,b end
    end
    if not lo then
        local prev,tau=0,2
        while tau<limit do
            if f(tau)>=0 then lo,hi=prev,tau;break end
            prev,tau=tau,tau+2
        end
        if not lo then
            if f(limit)>=0 then lo,hi=prev,limit else return nil end
        end
    end
    for _=1,12 do
        local mid=(lo+hi)/2
        if f(mid)>=0 then hi=mid else lo=mid end
    end
    return hi
end
M.solve=solve

local function vec(t)
    if type(t)~='table' then return nil end
    local x,y,z=C.num(t.x),C.num(t.y),C.num(t.z)
    if x and y and z then return x,y,z end
end
local function key_of(t,i)
    local id=C.num(t and t.ID)
    if id and id>0 then return string.format('%.0f',id) end
    return 'i'..i
end

local ptr={key=nil,keys={}}
local counts=nil
local missiles={}
local seq=0
local own_id=nil
local lines={launch=0,done=0,probe=0}
local function note(kind,cap,text)
    if lines[kind]>=cap then return end
    lines[kind]=lines[kind]+1
    C.log(log and log.INFO,text)
end

function M.reset() ptr={key=nil,keys={}};counts=nil;missiles={};seq=0;own_id=nil end

-- Called from status.collect every cycle, after the lock list is read:
-- launches (from the payload counts) and the current target. Returns the
-- index of the current target in ctx.lock_list (nil without records) and the
-- launches seen this cycle {fam=..., count=...}.
function M.pointer(ctx,now,n9,n7,n120)
    -- A new aircraft (respawn): nothing of the last one carries over.
    if ctx.own_id and ctx.own_id~=own_id then
        if own_id then M.reset() end
        own_id=ctx.own_id
    end
    local launched={}
    if n9 then
        local c={n9,n7,n120}
        if counts then
            for fam=1,3 do
                if c[fam]<counts[fam] then launched[#launched+1]={fam=fam,count=counts[fam]-c[fam]} end
            end
        end
        counts=c
    end
    local list=ctx.lock_list or {}
    local keys={}
    for i,t in ipairs(list) do keys[i]=key_of(t,i) end
    local pos={}
    for i,k in ipairs(keys) do pos[k]=i end
    if #keys==0 then ptr.key=nil
    elseif #keys==1 then ptr.key=keys[1]
    elseif not (ptr.key and pos[ptr.key]) then
        -- The current target went away: the one after it in the old order.
        local nextk,seen=nil,false
        for _,k in ipairs(ptr.keys) do
            if seen and pos[k] then nextk=k;break end
            if k==ptr.key then seen=true end
        end
        ptr.key=nextk or keys[1]
    end
    ptr.keys=keys
    local index=ptr.key and pos[ptr.key]
    ctx.launches={}
    for _,l in ipairs(launched) do
        for _=1,l.count do
            local target=index and list[index] or nil
            local shot={fam=l.fam,target=target,key=index and keys[index] or nil,index=index,n=#keys}
            ctx.launches[#ctx.launches+1]=shot
            -- FC3 steps the HUD target after an AIM-120 launch in TWS.
            if l.fam==3 and #keys>=2 and ctx.rmode==2 and index then
                index=index%#keys+1
                ptr.key=keys[index]
                shot.next_index=index
            end
        end
    end
    return index
end

-- Probe once or twice: does LoGetWorldObjects('ballistic') list our missile?
local function probe(ox,oy,oz)
    if lines.probe>=2 then return end
    local ok,list=pcall(LoGetWorldObjects,'ballistic')
    local n,near,names=0,0,{}
    if ok and type(list)=='table' then
        for _,o in pairs(list) do
            n=n+1
            local x,y,z=vec(type(o)=='table' and o.Position)
            if x and (x-ox)^2+(y-oy)^2+(z-oz)^2<5000^2 then
                near=near+1
                if #names<4 then names[#names+1]=tostring(o.Name) end
            end
        end
    end
    note('probe',2,string.format("launch probe: LoGetWorldObjects('ballistic') %s, %d objects, %d within 5 km of ownship%s",
        ok and 'answered' or 'failed',n,near,#names>0 and (' ('..table.concat(names,', ')..')') or ''))
end

-- Target position and velocity for a missile: its locked record, the world
-- object, a radar contact, else carried on from the last known for 15 s.
local function target_state(m,ctx,lookup,velocity)
    local id=m.tid
    if id then
        for _,t in ipairs(ctx.lock_list or {}) do
            if C.num(t.ID)==id then
                local x,y,z=vec(type(t.position)=='table' and t.position.p)
                local vx,vy,vz=vec(t.velocity)
                if x then return x,y,z,vx or 0,vy or 0,vz or 0,'lock' end
            end
        end
        local obj=ctx.object_allowed and lookup and lookup(id)
        if type(obj)=='table' then
            local x,y,z=vec(obj.Position)
            if x then
                local vx,vy,vz
                if velocity then vx,vy,vz=velocity(id) end
                return x,y,z,vx or m.tvx or 0,vy or m.tvy or 0,vz or m.tvz or 0,'world'
            end
        end
        if type(ctx.scan)=='table' then
            for _,w in pairs(ctx.scan) do
                local t=C.unwrap(w)
                if t and C.num(t.ID)==id then
                    local x,y,z=vec(type(t.position)=='table' and t.position.p)
                    local vx,vy,vz=vec(t.velocity)
                    if x then return x,y,z,vx or 0,vy or 0,vz or 0,'radar' end
                end
            end
        end
    end
    return nil
end

local function finish(m,now,why)
    m.done=true
    note('done',60,string.format('missile %d (%s at %s): %s %.1f s after launch; estimate at launch %s',
        m.n,NAMES[m.fam],m.tid and string.format('%.0f',m.tid) or 'no target',why,now-m.t0,
        m.tof0 and string.format('%.1f s',m.tof0) or 'none'))
end

-- Every export cycle, after the world update: new missiles from this
-- cycle's launches, flyout and timers. Results in ctx: ctx.tgo[id] =
-- {tgo, active} (earliest missile per target; tgo -2: in flight, no time),
-- ctx.pre_tof (time of flight for a launch now at the current target with
-- the selected missile), ctx.cur_tgo / ctx.cur_tta (earliest missile at the
-- current target, time to impact (-2 no time) / to active; -1 none),
-- ctx.in_flight.
function M.update(self,now,ctx,lookup,velocity)
    ctx.tgo,ctx.pre_tof,ctx.cur_tgo,ctx.cur_tta,ctx.in_flight={},-1,-1,-1,0
    local ox,oy,oz=vec(self and self.Position)
    if not ox then return end
    local vx,vy,vz=vec(C.safe(LoGetVectorVelocity))
    local own_speed=vx and math.sqrt(vx*vx+vy*vy+vz*vz) or 250
    for _,shot in ipairs(ctx.launches or {}) do
        seq=seq+1
        local t=shot.target
        local m
        local tx,ty,tz=vec(t and type(t.position)=='table' and t.position.p)
        local tvx,tvy,tvz=vec(t and t.velocity)
        tvx,tvy,tvz=tvx or 0,tvy or 0,tvz or 0
        local zone=t and ctx.zone_of and ctx.zone_of(t)
        local vc,range=0,nil
        if tx then
            local dx,dy,dz=tx-ox,ty-oy,tz-oz
            range=math.sqrt(dx*dx+dy*dy+dz*dz)
            if range>1 then vc=-(tvx*dx+tvy*dy+tvz*dz)/range end
        end
        m=model(shot.fam,own_speed,math.max(oy,ty or oy),zone and C.num(zone.RAERO) or nil,vc)
        m.n,m.t0,m.tid=seq,now,t and C.num(t.ID) or nil
        if m.tid and m.tid<=0 then m.tid=nil end
        m.px,m.py,m.pz=ox,oy,oz
        m.tvx,m.tvy,m.tvz=tvx,tvy,tvz
        if tx then
            m.tgo=solve(m,0,ox,oy,oz,tx,ty,tz,tvx,tvy,tvz,0,nil)
            m.tof0=m.tgo
            m.nosol=not m.tgo
        end
        m.next_solve,m.at=now+0.5,now
        missiles[#missiles+1]=m
        note('launch',60,string.format('launch: %s at %s (%s), %s; estimated time of flight %s (drag %s)%s',
            NAMES[shot.fam],m.tid and string.format('%.0f',m.tid) or 'no locked target',
            shot.index and string.format('#%d of %d, radar mode %d',shot.index,shot.n,ctx.rmode or -1) or 'no record',
            range and string.format('%.1f NM, closing %.0f kt',range/1852,vc*1.943844) or 'range unknown',
            m.tof0 and string.format('%.0f s',m.tof0) or 'none',
            m.from_raero and string.format('from RAERO %.1f NM',zone.RAERO/1852) or 'fixed',
            shot.next_index and string.format('; HUD target now #%d',shot.next_index) or ''))
        probe(ox,oy,oz)
    end
    -- Flyout and timers.
    local keep={}
    for _,m in ipairs(missiles) do
        if not m.done then
            local s=now-m.t0
            local tx,ty,tz,tvx,tvy,tvz,from=target_state(m,ctx,lookup,velocity)
            if tx then
                m.tx,m.ty,m.tz,m.tvx,m.tvy,m.tvz,m.seen=tx,ty,tz,tvx,tvy,tvz,now
            elseif m.tx and m.seen and now-m.seen<15 then
                local dt=now-m.seen
                tx,ty,tz,tvx,tvy,tvz=m.tx+m.tvx*dt,m.ty+m.tvy*dt,m.tz+m.tvz*dt,m.tvx,m.tvy,m.tvz
            end
            -- With object export the world list is authoritative: a target
            -- that was in it and left it was destroyed (or left the mission).
            local listed=m.tid and ctx.world==true and ctx.air and ctx.air[m.tid]~=nil
            if listed then m.listed=true end
            if m.listed and ctx.world==true and ctx.air and not listed then
                finish(m,now,'target left the world list (destroyed?)')
            elseif s>m.tmax then finish(m,now,'longest flight time passed')
            elseif not tx then
                if s>3 then finish(m,now,m.tid and 'target position lost (15 s without it)' or 'no target position') end
            else
                -- Fly on toward the predicted intercept point.
                local step=dist(m,s)-dist(m,m.s or 0)
                m.s=s
                local ax,ay,az=tx,ty,tz
                if m.tgo then ax,ay,az=tx+tvx*m.tgo,ty+tvy*m.tgo,tz+tvz*m.tgo end
                local dx,dy,dz=ax-m.px,ay-m.py,az-m.pz
                local d=math.sqrt(dx*dx+dy*dy+dz*dz)
                if d>1 and step>0 then
                    local k=math.min(1,step/d)
                    m.px,m.py,m.pz=m.px+dx*k,m.py+dy*k,m.pz+dz*k
                end
                if now>=m.next_solve or now<m.next_solve-5 then
                    m.next_solve=now+0.5
                    m.tgo=solve(m,s,m.px,m.py,m.pz,tx,ty,tz,tvx,tvy,tvz,0,m.tgo and m.tgo-0.5)
                    if m.act then
                        m.tta=solve(m,s,m.px,m.py,m.pz,tx,ty,tz,tvx,tvy,tvz,m.act,m.tta and m.tta-0.5)
                    end
                    m.at=now
                    if not m.tgo and not m.nosol then
                        note('done',60,string.format('missile %d (%s at %s): no intercept in the estimate %.1f s after launch (beyond its range, or the target turned away)',
                            m.n,NAMES[m.fam],m.tid and string.format('%.0f',m.tid) or 'no target',s))
                    end
                    m.nosol=not m.tgo
                    if m.nosol then m.left,m.active=nil,false end
                end
                if not m.done and m.tgo then
                    local left=m.tgo-(now-m.at)
                    if left<=0 then
                        m.impact_at=m.impact_at or now
                        if now-m.impact_at>2 then finish(m,now,'estimated impact passed') end
                        left=0
                    end
                    m.left=left
                    m.active=m.act and (m.tta==0 or (m.tta and m.tta-(now-m.at)<=0)) or false
                end
            end
            if not m.done then keep[#keep+1]=m end
        end
    end
    missiles=keep
    -- Per target: the earliest missile.
    local cur=ctx.primary and C.num(ctx.primary.ID)
    for _,m in ipairs(missiles) do
        if m.left and m.tid then
            local e=ctx.tgo[m.tid]
            if not e or e.tgo<0 or m.left<e.tgo then ctx.tgo[m.tid]={tgo=m.left,active=m.active} end
            if cur and m.tid==cur and (ctx.cur_tgo<0 or m.left<ctx.cur_tgo) then
                ctx.cur_tgo=m.left
                ctx.cur_tta=(m.act and m.tta and not m.active) and math.max(0,m.tta-(now-m.at)) or -1
            end
        elseif m.tid and m.nosol then
            if not ctx.tgo[m.tid] then ctx.tgo[m.tid]={tgo=-2,active=false} end
            if cur and m.tid==cur and ctx.cur_tgo==-1 then ctx.cur_tgo=-2 end
        end
    end
    ctx.in_flight=#missiles
    -- Time of flight for a launch now at the current target.
    local sel=ctx.selected or 0
    local t=ctx.primary
    if MODELS[sel] and t then
        local tx,ty,tz=vec(type(t.position)=='table' and t.position.p)
        if tx then
            local tvx,tvy,tvz=vec(t.velocity);tvx,tvy,tvz=tvx or 0,tvy or 0,tvz or 0
            local dx,dy,dz=tx-ox,ty-oy,tz-oz
            local range=math.sqrt(dx*dx+dy*dy+dz*dz)
            local vc=range>1 and -(tvx*dx+tvy*dy+tvz*dz)/range or 0
            local zone=ctx.primary_dlz
            local m=model(sel,own_speed,math.max(oy,ty),zone and C.num(zone.RAERO) or nil,vc)
            local tau=solve(m,0,ox,oy,oz,tx,ty,tz,tvx,tvy,tvz,0,M.pre_hint)
            ctx.pre_tof=tau or -1
            M.pre_hint=tau
        end
    end
end
function M.count() return #missiles end
return M
end
