-- VSD section (2.0): the raw radar picture parameters the upper-left VSD
-- (B-scope) needs and the other sections do not carry. Built from the sensor
-- data already collected for the status section (no extra API calls but
-- LoGetTrueAirSpeed).
-- Line: VSD1 time ok rmode prf_cur prf_sel scale_m half_az center_az width_az
--            el_center el_size cov_ok cov_lo cov_hi tdc_ok tdc_x tdc_f tas dest
--   ok        1 = sensor export allowed and a sight table: the VSD cover is
--             drawn; 0 = the plugin's VSD stays hidden and FC3's own VSD shows
--   rmode     as F15SNS2 (0 off, 1 RWS, 2 TWS, 3 STT, 4 VS, 5 BORE, 6 VERT,
--             7 SUPER SEARCH, 9 other, -1 unknown)
--   prf_*     0 unknown, 1 HI, 2 MED, 3 ILV (sight.PRF current / selection)
--   *_az, el  radians (antenna frame); scale_m: range scale; half_az: B-scope
--             half width (sight.scale.azimuth)
--   cov_*     altitude coverage of the elevation scan (m), cov_ok 1 if given
--   tdc_*     acquisition cursor: x -1..1 across the B-scope, f 0..1 of the
--             range scale (the convention export/radar.lua settled on)
--   tas       ownship true airspeed m/s (-1 unknown)
--   dest      number of the current steerpoint (-1 unknown)
-- Unknown PRF strings are logged once each.
return function(C,radar)
local M={}
local seen={}
local function prf(v)
    if type(v)~='string' then return 0 end
    local s=v:upper()
    if s=='HI' or s=='HIGH' then return 1 elseif s=='MED' or s=='MEDIUM' then return 2
    elseif s=='ILV' or s=='INTERLEAVED' then return 3 end
    if not seen[s] then seen[s]=true;C.log(log and log.INFO,'VSD: PRF value "'..s:sub(1,16)..'"') end
    return 0
end
function M.line(self,now,ctx)
    local sight=ctx.sight
    if not ctx.sensor_allowed or type(sight)~='table' then
        return string.format('VSD1 %.3f 0 -1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -1 -1\n',now)
    end
    local scale=type(sight.scale)=='table' and sight.scale or {}
    local zone=type(sight.ScanZone)=='table' and sight.ScanZone or {}
    local pos=type(zone.position)=='table' and zone.position or {}
    local size=type(zone.size)=='table' and zone.size or {}
    local cov=type(zone.coverage_H)=='table' and zone.coverage_H or {}
    local tdc=type(sight.TDC)=='table' and sight.TDC or {}
    local p=type(sight.PRF)=='table' and sight.PRF or {}
    local range=C.num(scale.distance,0)
    local lo,hi=C.num(cov.min),C.num(cov.max)
    local cov_ok=(lo and hi and hi>lo and lo>-30000 and hi<60000) and 1 or 0
    local tx,ty=C.num(tdc.x),C.num(tdc.y)
    local tdc_ok,tdc_f=0,0
    if tx and ty and range>0 and math.abs(tx)<=1.001 and math.abs(ty)<=1.001 then
        local map=type(ctx.radar_values)=='table' and ctx.radar_values[17] or 1
        tdc_ok=1;tdc_f=radar.tdc_range(ty,range,map)/range;tx=math.max(-1,math.min(1,tx))
    else tx=0 end
    local tas=C.num(C.safe(LoGetTrueAirSpeed),-1)
    local dest=-1
    local gp=type(ctx.route)=='table' and ctx.route.goto_point
    if type(gp)=='table' and C.num(gp.this_point_num) then dest=gp.this_point_num end
    return string.format('VSD1 %.3f 1 %d %d %d %.0f %.6f %.6f %.6f %.6f %.6f %d %.0f %.0f %d %.4f %.4f %.1f %d\n',
        now,ctx.rmode or -1,prf(p.current),prf(p.selection),range,C.num(scale.azimuth,0),C.num(pos.azimuth,0),
        C.num(size.azimuth,0),C.num(pos.elevation,0),C.num(size.elevation,0),cov_ok,lo or 0,hi or 0,tdc_ok,tx,tdc_f,tas,dest)
end
function M.append(parts,self,now,ctx)
    parts[#parts+1]=M.line(self,now,ctx)
    parts[#parts+1]=string.format('END %.3f\n',now)
end
return M
end
