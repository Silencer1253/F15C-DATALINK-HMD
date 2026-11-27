-- Radar section: scan-limit lines, the acquisition cursor (TDC) and the track
-- next to it ('hook'), built every export cycle from the sensor data already
-- collected for the status section, and the tracks of this cycle.
-- Line: F15RAD2 time on cursor cursor_az cursor_m sector left_az left_m
--       right_az right_m stt hook hook_az hook_m cov cov_lo cov_hi map
--   *_az, *_m   bearing from the nose (rad) and horizontal distance (m): the
--               plane the SIT draws in (pitch and bank taken into account)
--   cursor      1 = TDC shown: radar on in RWS or TWS with TDC data
--   hook        1 = a track lies next to the cursor on the radar display
--               (B-scope); without a lock the status block describes it
--   cov         1 = altitude coverage reported by the radar: cov_lo, cov_hi (m)
--   map         TDC range convention in use (see below)
-- TDC: x is across the B-scope (-1..1 = -/+ scale.azimuth). For y two range
-- conventions are possible: 1 'centred', range = (y+1)/2 * scale (the MiG-29's
-- sensor data shows y from -0.47 to +0.47), 2 'bottom-based', range =
-- y * scale. 1 is used until the data says otherwise: y below zero, the
-- altitude coverage span (FC3 works it out at the cursor range), or the range
-- of a target locked from RWS/TWS. Every decision goes to dcs.log, and the
-- raw values to Logs/F15DL_radar_trace.tsv (first 600 changes per flight).
return function(C)
local lfs=require('lfs')
local trace_path=lfs.writedir()..'Logs/F15DL_radar_trace.tsv'
local M={}
local HOOK_ON,HOOK_KEEP=0.06,0.09 -- hook distance on the B-scope, display fractions
-- DCS body frame: forward/up/right. Project the slant ray onto the horizontal
-- heading-up plane used by the tracks, including pitch and bank.
local function ray(own,az,el,distance)
    local p,b=C.num(own.Pitch) or 0,C.num(own.Bank) or 0
    local x,y,z=math.cos(el)*math.cos(az),math.sin(el),math.cos(el)*math.sin(az)
    local forward=math.cos(p)*x-math.sin(p)*math.cos(b)*y+math.sin(p)*math.sin(b)*z
    local right=math.sin(b)*y+math.cos(b)*z
    return C.atan2(right,forward),distance*math.sqrt(forward*forward+right*right)
end
M.ray=ray

-- TDC range convention: votes and the decision.
local cal
local function cal_reset()
    cal={map=1,why='default',neg=0,cov={0,0},ylo={9,9},yhi={-9,-9},locks={0,0},checks=0,
        last=nil,had_primary=false}
end
cal_reset()
local function note(message) C.log(log and log.INFO,'radar cursor: '..message) end
local function decide(map,why)
    if cal.map==map and cal.why~='default' then return end
    cal.map,cal.why=map,why
    note(string.format('TDC range convention %d (%s) from %s',map,map==1 and 'centred' or 'bottom-based',why))
end
local function tdc_range(y,scale,map)
    local f=map==1 and (y+1)/2 or y
    return math.max(0,math.min(1,f))*scale
end
-- Altitude coverage span: the radar reports the altitudes covered by its
-- elevation scan at one range; with elevation e and width w the span is
-- R * (tan(e+w/2) - tan(e-w/2)), which gives that range.
local function coverage_vote(y,scale,e,w,lo,hi)
    if not (e and w and lo and hi) or w<math.rad(1) or w>math.rad(60) or hi-lo<50 then return nil end
    local k=math.tan(e+w/2)-math.tan(e-w/2)
    if k<0.005 then return nil end
    local r=(hi-lo)/k
    local e1=math.abs(r-tdc_range(y,scale,1))/scale
    local e2=math.abs(r-tdc_range(y,scale,2))/scale
    if math.min(e1,e2)<0.04 and math.max(e1,e2)>0.12 then
        local h=e1<e2 and 1 or 2
        cal.cov[h]=cal.cov[h]+1
        cal.ylo[h]=math.min(cal.ylo[h],y);cal.yhi[h]=math.max(cal.yhi[h],y)
        local o=3-h
        if cal.cov[h]>=30 and cal.yhi[h]-cal.ylo[h]>=0.15 and cal.cov[o]*10<=cal.cov[h] and cal.locks[o]==0 then
            decide(h,string.format('the altitude coverage span (%d samples)',cal.cov[h]))
        end
    end
    return r
end
-- A lock made from RWS/TWS: the TDC of the cycle before is where the
-- target was designated on the B-scope.
local function lock_check(target,now)
    local last=cal.last
    if not last or now-last.t>0.35 or not target then return end
    local d,az=C.num(target.distance),C.num(target.fim)
    if not d or d<=0 or d>last.scale*1.1 then return end
    local r1,r2=tdc_range(last.y,last.scale,1),tdc_range(last.y,last.scale,2)
    local e1,e2=math.abs(d-r1)/last.scale,math.abs(d-r2)/last.scale
    cal.checks=cal.checks+1
    if cal.checks<=10 then
        note(string.format('lock check %d: target %.1f NM az %.1f; TDC %.3f %.3f, scale %.0f NM half %.0f deg; centred %.1f NM, bottom-based %.1f NM, TDC az %.1f',
            cal.checks,d/1852,az and math.deg(az) or -999,last.x,last.y,last.scale/1852,math.deg(last.half),r1/1852,r2/1852,math.deg(last.x*last.half)))
    end
    if cal.neg<5 and math.min(e1,e2)<0.06 and math.max(e1,e2)>0.12 then
        local h=e1<e2 and 1 or 2
        cal.locks[h]=cal.locks[h]+1
        if cal.locks[h]>=2 and cal.locks[3-h]==0 then decide(h,cal.locks[h]..' locks made with the cursor') end
    end
end

-- The track next to the cursor, on the B-scope (azimuth across, range up,
-- both as fractions of the display); the current one is kept a little longer.
local hook_key=nil
local function hook(ctx,own_alt,cursor_az,r,scale,half)
    local best,best_m,keep,keep_m
    for _,row in ipairs(ctx.track_rows or {}) do
        local cls=row[2]
        if cls>=0 and cls<=3 then
            local b=math.rad(row[3])
            local dz=(row[5]>-99000 and own_alt) and (row[5]-own_alt) or 0
            local slant=math.sqrt(row[4]*row[4]+dz*dz)
            if math.abs(b)<=half*1.05 and slant<=scale*1.05 then
                local fa,fr=(b-cursor_az)/(2*half),(slant-r)/scale
                local m=math.sqrt(fa*fa+fr*fr)
                if not best or m<best_m then best,best_m=row,m end
                if row.key==hook_key then keep,keep_m=row,m end
            end
        end
    end
    local pick=nil
    if keep and keep_m<=HOOK_KEEP and not (best~=keep and best_m<0.6*keep_m) then pick=keep
    elseif best and best_m<=HOOK_ON then pick=best end
    hook_key=pick and pick.key or nil
    if not pick then return nil end
    local dz=(pick[5]>-99000 and own_alt) and (pick[5]-own_alt) or 0
    return {row=pick,slant=math.sqrt(pick[4]*pick[4]+dz*dz)}
end

-- values: on, cursor, az, m, sector, left az/m, right az/m, STT, hook, az, m,
-- cov, lo, hi, map; scope: the raw cursor (nil without one).
function M.build(own,sight,locks,nav,allowed,rmode)
    local v={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,cal.map}
    if not allowed or type(sight)~='table' or sight.radar_on~=true then return v end
    v[1]=1
    local scale=type(sight.scale)=='table' and sight.scale or {}
    local zone=type(sight.ScanZone)=='table' and sight.ScanZone or {}
    local pos=type(zone.position)=='table' and zone.position or {}
    local size=type(zone.size)=='table' and zone.size or {}
    local cov=type(zone.coverage_H)=='table' and zone.coverage_H or {}
    local tdc=type(sight.TDC)=='table' and sight.TDC or {}
    local max_range=C.num(scale.distance)
    local half_scale=C.num(scale.azimuth)
    local elevation=C.num(pos.elevation) or 0
    local mode=type(nav)=='table' and nav.SystemMode
    local stt=type(mode)=='table' and mode.submode=='STT'
    local first,n=nil,0
    if type(locks)=='table' then for _,w in pairs(locks) do
        local t=C.unwrap(w);if t then n=n+1;first=t end
    end end
    if n~=1 then first=nil end
    local flags=first and C.num(first.flags)
    if type(mode)~='table' and flags then stt=math.floor(flags/8)%2==1 end
    v[10]=stt and 1 or 0
    local scope=nil
    if stt and first then
        -- STT: mark the tracked target's actual horizontal position.
        local target=type(first.position)=='table' and first.position.p
        local origin=own.Position;local heading=C.num(own.Heading)
        if type(target)=='table' and type(origin)=='table' and heading and
            C.num(target.x) and C.num(target.z) and C.num(origin.x) and C.num(origin.z) then
            local dx,dz=target.x-origin.x,target.z-origin.z
            local forward=dx*math.cos(heading)+dz*math.sin(heading)
            local right=-dx*math.sin(heading)+dz*math.cos(heading)
            v[2]=1;v[3]=C.atan2(right,forward);v[4]=math.sqrt(dx*dx+dz*dz)
        elseif C.num(first.fim) and C.num(first.fin) and C.num(first.distance) and first.distance>=0 then
            v[2]=1;v[3],v[4]=ray(own,first.fim,first.fin,first.distance)
        end
    elseif (rmode==1 or rmode==2) and max_range and max_range>0 and half_scale and half_scale>0 and
        half_scale<=math.pi and C.num(tdc.x) and C.num(tdc.y) and math.abs(tdc.x)<=1.001 and math.abs(tdc.y)<=1.001 then
        local x=math.max(-1,math.min(1,tdc.x))
        local r=tdc_range(tdc.y,max_range,cal.map)
        v[2]=1;v[3],v[4]=ray(own,x*half_scale,elevation,r)
        scope={x=x,y=tdc.y,r=r,scale=max_range,half=half_scale,el=elevation,el_size=C.num(size.elevation),
            dist_manual=C.num(pos.distance_manual)}
    end
    local lo,hi=C.num(cov.min),C.num(cov.max)
    if scope and lo and hi and hi>lo and lo>-30000 and hi<60000 then
        v[14],v[15],v[16]=1,lo,hi
    end
    local center,width=C.num(pos.azimuth),C.num(size.azimuth)
    -- Do not show a stale search sector while in STT.
    if not stt and center and width and width>0 and width<=2*math.pi and max_range and max_range>0 then
        v[5]=1
        v[6],v[7]=ray(own,center-width/2,elevation,max_range)
        v[8],v[9]=ray(own,center+width/2,elevation,max_range)
    end
    return v,scope
end

-- Trace: one row whenever the cursor, mode or scale changes (at most 2 per
-- second) and every 5 s otherwise, 600 rows per flight; lock checks as
-- comment rows.
local trace={rows=0,next=0,key=nil,file_new=true}
local function trace_write(text)
    local f=io.open(trace_path,trace.file_new and 'w' or 'a')
    if not f then return end
    if trace.file_new then
        f:write('time\ton\trmode\tmode\ttdc_x\ttdc_y\tscale_m\thalf_az\tcenter\twidth\televation\tel_size\tcov_min\tcov_max\tdist_manual\tmap\tr_cov\tr_centred\tr_bottom\tcursor_az\tcursor_m\thook\tpitch\tbank\n')
        trace.file_new=false
    end
    f:write(text);f:close()
end
local function trace_row(now,own,sight,nav,rmode,values,r_cov)
    if trace.rows>=600 then return end
    sight=type(sight)=='table' and sight or {}
    local t=type(sight.TDC)=='table' and sight.TDC or {};local s=type(sight.scale)=='table' and sight.scale or {}
    local z=type(sight.ScanZone)=='table' and sight.ScanZone or {};local p=type(z.position)=='table' and z.position or {}
    local size=type(z.size)=='table' and z.size or {};local cov=type(z.coverage_H)=='table' and z.coverage_H or {}
    local mode=type(nav)=='table' and nav.SystemMode;local sub=type(mode)=='table' and mode.submode or 'UNKNOWN'
    local tx,ty,sd=C.num(t.x) or -999,C.num(t.y) or -999,C.num(s.distance) or -1
    local key=string.format('%d %.2f %.2f %.0f %d',rmode or -1,tx,ty,sd,values[1])
    if key==trace.key and now<trace.next then return end
    if key~=trace.key and now<trace.next-4.5 then return end -- at most 2 rows per second
    trace.key,trace.next=key,now+5
    trace.rows=trace.rows+1
    trace_write(string.format('%.3f\t%d\t%d\t%s\t%.6f\t%.6f\t%.1f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.1f\t%.1f\t%.1f\t%d\t%.1f\t%.1f\t%.1f\t%.6f\t%.1f\t%d\t%.6f\t%.6f\n',
        now,values[1],rmode or -1,(tostring(sub):gsub('[^%w_]','')):sub(1,24),tx,ty,sd,C.num(s.azimuth) or -999,C.num(p.azimuth) or -999,
        C.num(size.azimuth) or -1,C.num(p.elevation) or -999,C.num(size.elevation) or -1,C.num(cov.min) or -99999,C.num(cov.max) or -99999,
        C.num(p.distance_manual) or -1,cal.map,r_cov or -1,ty>-2 and sd>0 and tdc_range(ty,sd,1) or -1,ty>-2 and sd>0 and tdc_range(ty,sd,2) or -1,
        values[3],values[4],values[11],C.num(own.Pitch) or -999,C.num(own.Bank) or -999))
end

local last_time=nil
function M.reset()
    cal_reset();hook_key=nil
    trace={rows=0,next=0,key=nil,file_new=true}
end
-- Before the sections are written: cursor, hook, convention evidence, trace.
function M.prepare(own,now,ctx)
    if last_time and now<last_time then M.reset() end
    last_time=now
    local values,scope=M.build(own,ctx.sight,ctx.locks,ctx.nav,ctx.sensor_allowed,ctx.rmode)
    ctx.hook=nil
    local r_cov=nil
    if scope then
        -- y below zero cannot be a bottom-based range: final once seen 5 times.
        if scope.y<-0.05 then
            cal.neg=cal.neg+1
            if cal.neg==5 then decide(1,'TDC y below zero') end
        end
        if cal.neg<5 then
            r_cov=coverage_vote(scope.y,scope.scale,scope.el,scope.el_size,values[14]==1 and values[15] or nil,values[14]==1 and values[16] or nil)
        end
        local own_alt=type(own.Position)=='table' and C.num(own.Position.y) or nil
        local h=hook(ctx,own_alt,values[3],scope.r,scope.scale,scope.half)
        if h then
            ctx.hook=h
            values[11]=1;values[12]=math.rad(h.row[3]);values[13]=h.row[4]
        end
    else hook_key=nil end
    -- A new lock right after a cycle with the cursor on the B-scope.
    local has_primary=ctx.primary~=nil
    if has_primary and not cal.had_primary then lock_check(ctx.primary,now) end
    cal.had_primary=has_primary
    cal.last=scope and {t=now,x=scope.x,y=scope.y,scale=scope.scale,half=scope.half} or nil
    values[17]=cal.map
    ctx.radar_values=values
    trace_row(now,own,ctx.sight,ctx.nav,ctx.rmode,values,r_cov)
end
function M.append(parts,own,now,ctx)
    local v=ctx.radar_values or M.build(own,ctx.sight,ctx.locks,ctx.nav,ctx.sensor_allowed,ctx.rmode)
    parts[#parts+1]=string.format('F15RAD2 %.3f %d %d %.9f %.3f %d %.9f %.3f %.9f %.3f %d %d %.9f %.3f %d %.1f %.1f %d\n',now,unpack(v))
    parts[#parts+1]=string.format('END %.3f\n',now)
end
-- One phrase for the export's perf line.
function M.summary()
    return string.format('TDC convention %d (%s), coverage votes %d/%d, lock votes %d/%d',
        cal.map,cal.why,cal.cov[1],cal.cov[2],cal.locks[1],cal.locks[2])
end
M.tdc_range=tdc_range
return M
end
