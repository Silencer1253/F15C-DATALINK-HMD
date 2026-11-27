-- F-15C DL export side. Loaded once from Saved Games/DCS/Scripts/Export.lua.
-- Read-only: uses only data the server allows to export; never sends commands
-- and needs no autoexec.cfg / unsafe-API permission.
-- Load budget: one data file per 0.1 s (Logs/F15DL_data_v2.txt, sections for
-- radar, status, tracks, threats and HMD contacts); the full world object list
-- is read only every 1-20 s, scaled to its measured cost (export/world.lua).
-- Every frame: one view-pose record line for the HMD, appended to a file kept
-- open (Logs/F15DL_pose_v2a.txt / _v2b.txt, export/pose.lua).
-- Optional Mods/tech/F15C_DL/export_user.lua (user's own file):
--   return {world=false}   -- no world scan at all: radar-only picture, no rings
--   return {scan_min=10}   -- at least 10 s between world scans (1-60)
if rawget(_G,"F15DL_EXPORT_INSTALLED") then return end
F15DL_EXPORT_INSTALLED=true
local lfs=require("lfs")
local root=lfs.writedir().."Mods/tech/F15C_DL/"
local path=lfs.writedir().."Logs/F15DL_data_v2.txt"
local C=dofile(root.."export/common.lua")
local T=dofile(root.."target_type.lua")
local missiles=dofile(root.."export/missiles.lua")(C)
local status=dofile(root.."export/status.lua")(C,T,missiles)
local tracks=dofile(root.."export/tracks.lua")(C,status.classify)
local threats=dofile(root.."export/threats.lua")(C,root)
local user={}
do
    local ok,t=pcall(dofile,root.."export_user.lua")
    if ok and type(t)=="table" then user=t end
end
local world=dofile(root.."export/world.lua")(C,threats.match,threats.options,user)
local radar=dofile(root.."export/radar.lua")(C)
local pose=dofile(root.."export/pose.lua")(C)
local hmd=dofile(root.."export/hmd.lua")(C,status.classify)
local clock=(os and os.clock) or function() return 0 end
local previous=LuaExportAfterNextFrame
local previous_stop=LuaExportStop
local next_time,last_time=0,nil
local reported,threat_reported,previous_reported=false,false,false
local pose_reported,hmd_reported,missiles_reported=false,false,false
-- Load statistics, written to dcs.log once a minute while flying the F-15C.
local perf={t=0,n=0,max=0,next=nil}
local function report(now)
    if not perf.next then perf.next=now+60;return end
    if now<perf.next then return end
    local s=world.stats
    C.log(log and log.INFO,string.format("perf: export %.2f ms per second (%d cycles, max %.1f ms); world %d objects, %d scans, scan avg %.1f ms max %.1f ms, every %.1f s, sort %.1f ms",
        perf.t/60,perf.n,perf.max,s.objects,s.scans,s.scans>0 and s.api_ms/s.scans or 0,s.max_api_ms,s.interval,s.sort_ms))
    local w,ms,mode=pose.take_stats()
    C.log(log and log.INFO,string.format("HMD pose: %d records in 60 s (%s), %.2f ms per second; camera %s, Bank sign %d; cursor: %s",
        w,mode,ms/60,pose.stats.valid==1 and "in cockpit" or "not in cockpit / no camera",pose.stats.sign,radar.summary()))
    perf.t,perf.n,perf.max,perf.next=0,0,0,now+60
    s.scans,s.api_ms,s.sort_ms,s.max_api_ms=0,0,0,0
end

local function publish(self,now)
    if type(self)~="table" or self.Name~="F-15C" then return end
    local w0=clock()
    world.work() -- sort out a pending world scan, at most a slice per frame
    if last_time and now<last_time then next_time=0;perf.next=nil;world.reset();hmd.reset();pose.reset();radar.reset();missiles.reset() end -- mission restarted
    last_time=now
    if now<next_time and next_time-now<1 then
        perf.t=perf.t+(clock()-w0)*1000
        return
    end
    next_time=now+0.1
    local ctx=status.collect(self,now)
    if user.world==false then ctx.object_allowed=false end -- same picture as a server without object export
    world.update(self,now,ctx)
    status.resolve_primary(ctx,world.object)
    ctx.velocity=hmd.velocity
    -- Missiles in flight: flyout and timers (needs the world update).
    local okm,errm=pcall(missiles.update,self,now,ctx,world.object,hmd.velocity)
    if not okm and not missiles_reported then
        missiles_reported=true
        C.log(log and log.ERROR,"missile tracker: "..tostring(errm))
    end
    -- Tracks first: the radar cursor picks its nearest track from them, and
    -- without a lock the status block describes that track.
    tracks.build(self,now,ctx)
    radar.prepare(self,now,ctx)
    local parts={string.format("F15DL2 %.3f\n",now),"@R\n"}
    radar.append(parts,self,now,ctx)
    parts[#parts+1]="@S\n"
    status.append(parts,self,now,ctx)
    parts[#parts+1]="@T\n"
    tracks.append(parts,self,now,ctx)
    parts[#parts+1]="@H\n"
    local mark=#parts
    local ok,err=pcall(threats.append,parts,self,now,ctx)
    if not ok then
        for i=#parts,mark+1,-1 do parts[i]=nil end
        parts[#parts+1]=string.format("F15THR1 %.3f 0\nEND %.3f\n",now,now)
        if not threat_reported then threat_reported=true;C.log(log and log.ERROR,"threat exporter: "..tostring(err)) end
    end
    parts[#parts+1]="@M\n"
    mark=#parts
    ok,err=pcall(hmd.append,parts,self,now,ctx)
    if not ok then
        for i=#parts,mark+1,-1 do parts[i]=nil end
        parts[#parts+1]=string.format("F15HMD1 %.3f 2 0 -99\nEND %.3f\n",now,now)
        if not hmd_reported then hmd_reported=true;C.log(log and log.ERROR,"HMD exporter: "..tostring(err)) end
    end
    parts[#parts+1]=string.format("F15DL2END %.3f\n",now)
    local file=io.open(path,"w")
    if file then file:write(table.concat(parts));file:close() end
    local spent=(clock()-w0)*1000
    perf.t,perf.n=perf.t+spent,perf.n+1
    if spent>perf.max then perf.max=spent end
    report(now)
end

function LuaExportAfterNextFrame()
    if previous then
        local ok,err=pcall(previous)
        if not ok and not previous_reported then
            previous_reported=true
            C.log(log and log.ERROR,"an earlier Export.lua hook failed (not F15DL): "..tostring(err))
        end
    end
    local self=C.safe(LoGetSelfData)
    local now=C.num(C.safe(LoGetModelTime),0)
    local ok,err=pcall(pose.write,self,now)
    if not ok and not pose_reported then
        pose_reported=true
        C.log(log and log.ERROR,"HMD pose: "..tostring(err))
    end
    ok,err=pcall(publish,self,now)
    if not ok and not reported then
        reported=true
        C.log(log and log.ERROR,"exporter: "..tostring(err))
    end
end
function LuaExportStop()
    pose.close()
    if previous_stop then
        local ok,err=pcall(previous_stop)
        if not ok then C.log(log and log.ERROR,"an earlier LuaExportStop failed (not F15DL): "..tostring(err)) end
    end
end
local scan_min=tonumber(user.scan_min) -- clamped the same way in export/world.lua
C.log(log and log.INFO,"F-15C DL export hook installed v0.9.12"..(user.world==false and " (world scan off by export_user.lua)" or "")
    ..(scan_min and string.format(" (world scan at least every %g s)",math.max(1,math.min(60,scan_min))) or ""))
