-- Per-frame view pose for the HMD, one record line per frame, in two files
-- (Logs/F15DL_pose_v2a.txt, Logs/F15DL_pose_v2b.txt). Read-only export data
-- only: LoGetCameraPosition, LoGetSelfData.
-- 'stream' (preferred): one handle kept open; each record is appended and
--   flushed. After ROTATE records the other file is opened (truncated) first,
--   then a line 'F15POSEROT <other file>' ends the current one, so a reader
--   that keeps its own handle open follows the records without reopening any
--   file, and neither file grows past a few kB. Needs file:flush or
--   file:setvbuf (DCS 2.9's export file handles have no file:seek); checked
--   by reading the record back through another handle on the first records
--   and every 2 s after.
-- 'reopen' (fallback, as 0.9.6): each record is written to file a by opening,
--   writing and closing it. The first error and every mode are logged.
--   F15POSE1 seq t valid fx fy fz ux uy uz ax ay az bx by bz cx cy cz sign wmode
-- f, u  view (camera) forward and up unit vectors, world frame:
--       x north, y up, z east
-- a, b  aircraft forward and up unit vectors (Heading, Pitch, Bank)
-- c     view position minus aircraft position, metres, world frame
-- valid 1 = F-15C and the view is in the cockpit (within 15 m), else 0
-- sign  +1 when a positive Bank is a right roll. Checked in flight: with the
--       head level in the cockpit the view's right vector lies in the wing
--       plane, which only the correct sign reproduces when banked.
-- wmode 3 = stream, 2 = reopen
return function(C)
local lfs=require('lfs')
local M={}
local DIR=lfs.writedir()..'Logs/'
local NAMES={'F15DL_pose_v2a.txt','F15DL_pose_v2b.txt'}
local ROTATE=32
local file=nil          -- stream handle
local current=1         -- file being written
local count=0           -- records in the current stream file
local mode='stream'
local methods=nil       -- what this Lua build's file handles offer
local verified,next_check=false,nil
local started=false
local reported={}
local seq=0
local score,sign=0,1
local idle_written=false
M.stats={writes=0,sign=1,score=0,valid=0,mode='stream',failed=0,rotations=0}
local clock=(os and os.clock) or function() return 0 end
local spent=0
local function once(key,message)
    if reported[key] then return end
    reported[key]=true
    C.log(log and log.INFO,'HMD pose: '..message)
end

local function vec(t)
    if type(t)~='table' then return nil end
    local x,y,z=C.num(t.x),C.num(t.y),C.num(t.z)
    if x and y and z then return x,y,z end
end
local function unit(x,y,z)
    local n=math.sqrt(x*x+y*y+z*z)
    if n<1e-6 then return nil end
    return x/n,y/n,z/n
end
-- Aircraft forward and up vectors; s*bank > 0 = right roll.
local function axes(h,p,b,s)
    local ch,sh,cp,sp=math.cos(h),math.sin(h),math.cos(p),math.sin(p)
    local cb,sb=math.cos(b),s*math.sin(b)
    local ux,uy,uz=-sp*ch,cp,-sp*sh -- up at zero bank
    local rx,ry,rz=-sh,0,ch         -- right at zero bank
    return cp*ch,sp,cp*sh,cb*ux+sb*rx,cb*uy+sb*ry,cb*uz+sb*rz
end
M.axes=axes

local function close(f) if f then pcall(function() f:close() end) end end
local function fall_back(why)
    close(file);file=nil
    mode='reopen';M.stats.mode='reopen'
    once('fallback','record stream not usable ('..tostring(why)..'); writing each record by reopening the file')
end
-- Which methods the file handles of this Lua build have (logged once).
local function probe(f)
    local has={}
    for _,name in ipairs({'write','flush','setvbuf','seek'}) do
        local ok,v=pcall(function() return f[name] end)
        has[name]=ok and type(v)=='function'
    end
    local function yn(v) return v and 'yes' or 'no' end
    once('methods',string.format('file handle methods: write %s, flush %s, setvbuf %s, seek %s',
        yn(has.write),yn(has.flush),yn(has.setvbuf),yn(has.seek)))
    return has
end
-- Open (truncate) stream file i, unbuffered when there is no flush.
local function open_stream(i)
    local f,err=io.open(DIR..NAMES[i],'wb')
    if not f then return nil,'open: '..tostring(err) end
    methods=methods or probe(f)
    if not methods.write or not (methods.flush or methods.setvbuf) then
        close(f);return nil,'file handles have neither flush nor setvbuf'
    end
    if not methods.flush then
        local ok,err2=pcall(function() f:setvbuf('no') end)
        if not ok then close(f);return nil,'setvbuf: '..tostring(err2) end
    end
    return f
end
local function emit(text)
    file:write(text)
    if methods.flush then file:flush() end
end
local function put_stream(now,line)
    if not file then
        -- First record of this export session: both files start empty, so
        -- nothing from an earlier mission is taken for new.
        if not started then
            started=true
            local other=io.open(DIR..NAMES[3-current],'wb');close(other)
        end
        local f,err=open_stream(current)
        if not f then fall_back(err);return false end
        file,count=f,0
    end
    local ok,err=pcall(emit,line)
    if not ok then fall_back(err);return false end
    count=count+1
    -- The record must be readable through another handle right away.
    if not verified or now>=next_check or now<next_check-10 then
        local r=io.open(DIR..NAMES[current],'rb')
        local back=r and r:read('*a')
        close(r)
        if type(back)~='string' or back:sub(-#line)~=line then
            fall_back(verified and 'record read back differs' or 'record not readable back through another handle')
            return false
        end
        verified,next_check=true,now+2
        once('stream',string.format('writing a record stream through one handle kept open (two files, %d records each)',ROTATE))
    end
    if count>=ROTATE then
        local nxt=3-current
        local f,ferr=open_stream(nxt) -- truncated before the pointer to it is written
        if not f then fall_back(ferr);return true end
        ok,err=pcall(emit,string.format('F15POSEROT %s\n',NAMES[nxt]))
        close(file)
        file,current,count=f,nxt,0
        M.stats.rotations=M.stats.rotations+1
        if not ok then fall_back(err) end
    end
    return true
end
local function put_reopen(line)
    local f,err=io.open(DIR..NAMES[1],'wb')
    if not f then M.stats.failed=M.stats.failed+1;once('open','cannot open '..DIR..NAMES[1]..': '..tostring(err));return false end
    local ok,werr=f:write(line)
    f:close()
    if ok==nil and werr then M.stats.failed=M.stats.failed+1;once('write','write failed: '..tostring(werr));return false end
    once('reopen','writing each record by reopening the file')
    return true
end
-- The writer mode goes on the end of the record once it is known.
local function put(now,record)
    local c0=clock()
    local ok=false
    if mode=='stream' then ok=put_stream(now,record..' 3\n') end
    if not ok and mode=='reopen' then ok=put_reopen(record..' 2\n') end
    if ok then M.stats.writes=M.stats.writes+1 end
    spent=spent+(clock()-c0)
end
-- Writes and milliseconds spent since the last call (for the perf line).
function M.take_stats()
    local w,t=M.stats.writes,spent*1000
    M.stats.writes,spent=0,0
    return w,t,mode
end

-- Evidence for the Bank sign, only from banked flight with the view in the
-- cockpit; a little head roll does not matter, 600 frames of memory.
local function check_sign(fx,fy,fz,ux,uy,uz,h,p,b)
    local ab=math.abs(b)
    if ab<math.rad(15) or ab>math.rad(75) then return end
    local rx,ry,rz=fy*uz-fz*uy,fz*ux-fx*uz,fx*uy-fy*ux -- view right = f x u
    local _,_,_,px,py,pz=axes(h,p,b,1)
    local _,_,_,mx,my,mz=axes(h,p,b,-1)
    local ep,em=math.abs(rx*px+ry*py+rz*pz),math.abs(rx*mx+ry*my+rz*mz)
    if ep<em-0.15 then score=math.min(score+1,600) elseif em<ep-0.15 then score=math.max(score-1,-600) end
    local new=sign
    if score>=120 then new=1 elseif score<=-120 then new=-1 end
    if new~=sign then
        sign=new
        C.log(log and log.INFO,'HMD: Bank sign set to '..sign..' from banked flight')
    end
end

local any_written=false
function M.write(self,now)
    local own=type(self)=='table' and self.Name=='F-15C'
    if not own then
        if not idle_written and any_written then
            seq=seq+1
            put(now,string.format('F15POSE1 %d %.3f 0',seq,now))
        end
        idle_written=true
        return
    end
    any_written=true
    idle_written=false
    seq=seq+1
    local cam=C.safe(LoGetCameraPosition)
    local fx,fy,fz,ux,uy,uz,cx,cy,cz
    if type(cam)=='table' then
        fx,fy,fz=vec(cam.x);ux,uy,uz=vec(cam.y)
        local px,py,pz=vec(cam.p);local ox,oy,oz=vec(self.Position)
        if px and ox then cx,cy,cz=px-ox,py-oy,pz-oz end
    end
    local h,p,b=C.num(self.Heading),C.num(self.Pitch),C.num(self.Bank)
    if fx and ux then
        fx,fy,fz=unit(fx,fy,fz)
        if fx then
            -- Up made exactly perpendicular to forward.
            local d=ux*fx+uy*fy+uz*fz
            ux,uy,uz=unit(ux-d*fx,uy-d*fy,uz-d*fz)
        end
    else fx,ux=nil,nil end
    local valid=fx and ux and cx and h and p and b and (cx*cx+cy*cy+cz*cz)<225
    if not valid then
        M.stats.valid=0
        put(now,string.format('F15POSE1 %d %.3f 0',seq,now))
        return
    end
    check_sign(fx,fy,fz,ux,uy,uz,h,p,b)
    local ax,ay,az,bx,by,bz=axes(h,p,b,sign)
    M.stats.valid=1;M.stats.sign=sign;M.stats.score=score
    put(now,string.format('F15POSE1 %d %.3f 1 %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.2f %.2f %.2f %d',
        seq,now,fx,fy,fz,ux,uy,uz,ax,ay,az,bx,by,bz,cx,cy,cz,sign))
end
function M.reset() score,sign=0,1 end
-- Mission end: both files left empty, so a cockpit started later does not
-- take these records for new ones.
function M.close()
    close(file);file=nil
    for i=1,2 do close((io.open(DIR..NAMES[i],'wb'))) end
    started,current,count=false,1,0
end
function M.mode() return mode end
M.paths={DIR..NAMES[1],DIR..NAMES[2]}
M.names=NAMES
M.ROTATE=ROTATE
return M
end
