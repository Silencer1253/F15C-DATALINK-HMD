-- Comparison trace (2.0): one row a second while a target is locked, with
-- the computer's clock (to match screenshot file names), to set FC3's own
-- displays against the plugin's: FC3's launch-zone numbers as exported, the
-- target geometry, and the plugin's missile times.
-- Logs/F15DL_compare.tsv, rewritten each flight, at most 4000 rows; and
-- snapshots of the cockpit's indicator text (below).
-- Columns: clock model_t range_nm closure_kt own_alt_ft own_tas_kt own_mach
--   tgt_kt aspect_deg raero_nm rpi_nm rtr_nm rmin_nm scale_nm shoot
--   pre_tof_s cur_tti_s cur_tta_s in_flight rmode
return function(C)
local lfs=require('lfs')
local path=lfs.writedir()..'Logs/F15DL_compare.tsv'
local M={}
local rows,next_t,fresh=0,-1,true
-- Indicator text (list_indication, the export API's text of the cockpit's
-- displays; the friend's 1.2 build dumps it in its diagnostics): a snapshot
-- at the first lock, 5 s after each of the first launches, then every 30 s
-- while locked, at most 12, to Logs/F15DL_indications.txt. If FC3 lists its
-- HUD / VSD texts there (times of flight, closure), they can be read as is.
local function clock()
    if os and os.date then local ok,s=pcall(os.date,'%H:%M:%S');if ok and type(s)=='string' then return s end end
    return '-'
end
local ind_path=lfs.writedir()..'Logs/F15DL_indications.txt'
local snaps,next_snap,ind_fresh,flying,launch_snap=0,-1,true,0,nil
function M.reset() rows,next_t,fresh=0,-1,true;snaps,next_snap,ind_fresh,flying,launch_snap=0,-1,true,0,nil end
local function snapshot(now,why,stamp)
    if snaps>=12 or type(list_indication)~='function' then return end
    local f=io.open(ind_path,ind_fresh and 'w' or 'a')
    if not f then return end
    ind_fresh=false;snaps=snaps+1
    f:write(string.format('=== %s model %.1f: %s\n',stamp,now,why))
    for i=0,15 do
        local ok,v=pcall(list_indication,i)
        if ok and type(v)=='string' and #v>0 then
            f:write(string.format('--- list_indication(%d), %d chars\n',i,#v),v:sub(1,6000),'\n')
        end
    end
    f:close()
end
function M.row(now,self,ctx,g)
    local n=ctx.in_flight or 0
    if n>flying then launch_snap=now+5 end
    flying=n
    if launch_snap and now>=launch_snap then launch_snap=nil;snapshot(now,'5 s after a launch',clock()) end
    if now>=next_snap or next_snap-now>60 then
        snapshot(now,snaps==0 and 'first lock' or 'locked',clock())
        next_snap=now+30
    end
    if now<next_t and next_t-now<5 then return end
    next_t=now+1
    if rows>=4000 then return end
    local f=io.open(path,fresh and 'w' or 'a')
    if not f then return end
    if fresh then
        f:write('clock\tmodel_t\trange_nm\tclosure_kt\town_alt_ft\town_tas_kt\town_mach\ttgt_kt\taspect_deg\traero_nm\trpi_nm\trtr_nm\trmin_nm\tscale_nm\tshoot\tpre_tof_s\tcur_tti_s\tcur_tta_s\tin_flight\trmode\n')
        fresh=false
    end
    local z=g.dlz or {}
    local function nm(v) v=C.num(v);return v and string.format('%.2f',v/1852) or '-' end
    local pos=type(self.Position)=='table' and self.Position or {}
    f:write(string.format('%s\t%.1f\t%s\t%.0f\t%.0f\t%.0f\t%.2f\t%.0f\t%.1f\t%s\t%s\t%s\t%s\t%s\t%d\t%.1f\t%.1f\t%.1f\t%d\t%d\n',
        clock(),now,nm(g.range),(C.num(g.closure,0))*1.943844,(C.num(pos.y,0))*3.280839895,
        C.num(C.safe(LoGetTrueAirSpeed),0)*1.943844,C.num(C.safe(LoGetMachNumber),0),C.num(g.gs,-1),C.num(g.aspect,-1),
        nm(z.RAERO),nm(z.RPI),nm(z.RTR),nm(z.RMIN),nm(g.scale),g.shoot or 0,
        C.num(ctx.pre_tof,-1),C.num(ctx.cur_tgo,-1),C.num(ctx.cur_tta,-1),ctx.in_flight or 0,ctx.rmode or -1))
    f:close()
    rows=rows+1
end
return M
end
