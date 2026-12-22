-- F-15C DL HMD device (avLuaDevice, id 111). Reads the per-frame view pose
-- (Logs/F15DL_pose_v2a.txt / _v2b.txt, written by the export side every
-- frame) and the 10 Hz data file (sections @M HMD contacts and @S status),
-- places contacts and the locked target on the helmet display - milliradians
-- from the line of sight, x right, y up - and drives the helmet page
-- parameters F15HMD_*. Display only: it writes no simulator parameter and
-- sends no command.
local dev=GetSelf()
local lfs=require("lfs")
local root=lfs.writedir().."Mods/tech/F15C_DL/"
local scripts=root.."Cockpit/Scripts/"
local H=dofile(scripts.."hmd_settings.lua")(scripts,root)
local writes=0
local function P(name)
    local h=get_param_handle("F15HMD_"..name)
    local last
    return {set=function(_,v) if v~=last then last=v;writes=writes+1;h:set(v) end end}
end
local function record(message) if log and log.write then log.write("F15DL",log.INFO,"HMD: "..message) end end
local clock=(os and os.clock) or function() return 0 end
local POSE_DIR=lfs.writedir().."Logs/"
local POSE_A,POSE_B="F15DL_pose_v2a.txt","F15DL_pose_v2b.txt"
local data_path=lfs.writedir().."Logs/F15DL_data_v2.txt"
local DT=0.01
local RAD,DEG=math.pi/180,180/math.pi
local SLOTS=H.contact_slots
local COS_FOV=math.cos(H.contact_fov*RAD)
local COS_HUD=math.cos(H.hud_radius*RAD)
local COS_HUD_TD=math.cos(H.hud_td_radius*RAD)
local TAN_HUD=math.tan(H.hud_center_down*RAD)

-- Commands. 2142/2143: head angles the simulator sends to cockpit devices
-- (yaw positive left, pitch positive up, degrees); shown on DIAG only.
local CMD={ONOFF=32440,RANGE=32441,DCLT=32442,DIAG=32443}
local SVC_H,SVC_V=2142,2143

-- Parameters.
local on,world,blocks,cockpit=P("ON"),P("WORLD"),P("BLK"),P("CK")
local ias,aoa,mach,gload,gmax_p,hdg,los_hdg=P("IAS"),P("AOA"),P("MACH"),P("G"),P("GMAX"),P("HDG"),P("LOS")
local alt_k,alt_h,alt_low,alt_s=P("ALTK"),P("ALTH"),P("ALTLOW"),P("ALTS")
local mode,wsel,wcnt,wvar=P("MODE"),P("WSEL"),P("WCNT"),P("WVAR")
local tgt,trng,vc=P("TGT"),P("TRNG"),P("VC")
-- F-15E style: ASE circle with an AMRAAM selected (1 dashed, 2 solid with a
-- lock), centre cross otherwise; time of flight / to impact (TOFM 1 before
-- launch, 2 after, flashing with FLASH), time to active; bullseye to ownship.
local ase,cross_p,tof,tofm,tta,flash=P("ASE"),P("CROSS"),P("TOF"),P("TOFM"),P("TTA"),P("FLASH")
local bul_v,bul_b,bul_r=P("BULV"),P("BULB"),P("BULR")
local dlz_mid=P("DLZ_MID")
-- Missile range bar (launch zone).
local dlz_v,dlz_s,dlz_x0,dlz_shoot=P("DLZ_V"),P("DLZ_S"),P("DLZ_X0"),P("DLZ_SHOOT")
local dlz_ymin,dlz_ytr,dlz_ypi,dlz_ymax,dlz_ytgt=P("DLZ_YMIN"),P("DLZ_YTR"),P("DLZ_YPI"),P("DLZ_YMAX"),P("DLZ_YTGT")
local dlz_vmin,dlz_vpi,dlz_vmax=P("DLZ_VMIN"),P("DLZ_VPI"),P("DLZ_VMAX")
local note,note_v=P("NOTE"),P("NOTEV")
local slot={}
for i=1,SLOTS do
    local p="C"..i.."_"
    slot[i]={s=P(p.."S"),d=P(p.."D"),x=P(p.."X"),y=P(p.."Y"),r=P(p.."R"),a=P(p.."A"),n=P(p.."N"),t=P(p.."T"),ta=P(p.."TA"),shown=false}
end
local td_v,td_x,td_y,td_r,td_f=P("TD_V"),P("TD_X"),P("TD_Y"),P("TD_R"),P("TD_F")
local td_t,td_ta,td_sh=P("TD_T"),P("TD_TA"),P("TD_SH")
local loc_v,loc_rot,loc_deg=P("LOC_V"),P("LOC_ROT"),P("LOC_DEG")
local bs_v,bs_x,bs_y=P("BS_V"),P("BS_X"),P("BS_Y")
local diag=P("DIAG")
local D={}
for _,k in ipairs({"POSE","AGE","RATE","HY","HP","SVC","SY","SP","SIGN","ROWS","VIS","SRC","READ","WM","MISS","DZA","DZP","DZT","DZM","DZS","DZW"}) do D[k]=P("D_"..k) end

-- State.
local counter=0
local looking_through_hud,looking_into_cockpit=false,false
local hmd_on,range_index,declutter,diag_on=true,H.default_range,0,false
local note_until=0
local pose={seq=-1,valid=false,t=0,f={0,0,1},u={0,1,0},a={1,0,0},b={0,1,0},c={0,0,0},sign=1}
local pose_seen_at,pose_rate_n,pose_rate_t0,pose_rate=-1000,0,0,0
local contacts,contacts_t,source,g_export={},nil,2,nil
local status={tgt=0,range=-1,closure=-99999,rmode=-1,wvalid=0,n9=0,n7=0,n120=0,sel=0,var=0,pre=-1,ctgo=-1,ctta=-1,bul=nil}
local gmax=nil
local last_stamp=nil
local svc={h=0,v=0,at=-1000}
local sensors=nil
local perf_t,perf_n,perf_max,perf_next=0,0,0,nil
local last_pose_state,last_sign=nil,nil

local function acquire() local ok,v=pcall(get_base_data);sensors=ok and v or nil end
local function read(method)
    if not sensors then return nil end
    local ok,v=pcall(function() return sensors[method](sensors) end)
    if ok and type(v)=="number" and v==v and math.abs(v)<1e9 then return v end
end
local function show_note(code,value) note:set(code);note_v:set(value or 0);note_until=counter+200 end

-- View pose (export/pose.lua). The export side appends one record line per
-- frame to Logs/F15DL_pose_v2a.txt or _v2b.txt and goes on in the other file
-- after a line 'F15POSEROT <file>' (writer mode 3, stream), or rewrites file
-- a every frame (writer mode 2, reopen). While it streams, this side keeps a
-- read handle open on the current file and reads only what was added since
-- the last update ('follow': one read call, no reopening). Otherwise
-- ('reopen', as 0.9.6) the current file is opened, read and closed every
-- update. If no new record arrives for 0.25 s, both files are read once from
-- the start: a newer record there than the one last read means the handle
-- missed it (logged; following is given up for good after 3 times; a gap of
-- more than 200 records is a pause, not a miss). With no newer record the
-- handle is closed until records come again, so this side never holds a file
-- the export may want to reopen.
local writer_mode=0
local reader={mode="reopen",name=POSE_A,h=nil,buf="",misses=0,follow_ok=true,idle_until=0,hold=false}
local function parse_pose(line)
    local seq,t,valid,rest=line:match("^F15POSE1 (%d+) (%-?[%d%.]+) (%d)(.*)")
    seq=tonumber(seq)
    if not seq or seq==pose.seq then return end
    pose.seq=seq;pose.t=tonumber(t) or pose.t;pose_seen_at=counter;reader.hold=false
    pose_rate_n=pose_rate_n+1
    local v={}
    for x in rest:gmatch("%S+") do v[#v+1]=tonumber(x) end
    if valid~="1" then pose.valid=false;writer_mode=v[1] or writer_mode;return end
    if #v<17 then pose.valid=false;return end
    for i=1,16 do if not v[i] or v[i]~=v[i] then pose.valid=false;return end end
    pose.f[1],pose.f[2],pose.f[3]=v[1],v[2],v[3]
    pose.u[1],pose.u[2],pose.u[3]=v[4],v[5],v[6]
    pose.a[1],pose.a[2],pose.a[3]=v[7],v[8],v[9]
    pose.b[1],pose.b[2],pose.b[3]=v[10],v[11],v[12]
    pose.c[1],pose.c[2],pose.c[3]=v[13],v[14],v[15]
    pose.sign=v[16];writer_mode=v[17] or writer_mode
    pose.valid=true
end
local function seq_of(line) return tonumber(line:match("^F15POSE1 (%d+) ")) end
-- Last complete record line in text, and the file named by a rotation line
-- after it.
local function scan_text(text)
    local rec,rot=nil,nil
    for line in text:gmatch("([^\n]*)\n") do
        if line:sub(1,9)=="F15POSE1 " then rec=line;rot=nil
        elseif line:sub(1,11)=="F15POSEROT " then
            local n=line:sub(12):match("^(%S+)")
            if n==POSE_A or n==POSE_B then rot=n end
        end
    end
    return rec,rot
end
local function read_file(name)
    local f=io.open(POSE_DIR..name,"rb")
    if not f then return nil end
    local text=f:read("*a");f:close()
    return type(text)=="string" and text or nil
end
local function close_follow()
    if reader.h then pcall(function() reader.h:close() end);reader.h=nil end
    reader.buf=""
end
local function stop_following(why,for_good)
    close_follow();reader.mode="reopen"
    if for_good then
        reader.follow_ok=false
        record("pose file: following the record stream given up ("..tostring(why).."); reading by reopening the file")
    end
end
-- What the kept-open handle delivers since the last call: last record, rotation.
local function follow_read()
    local ok,chunk=pcall(function() return reader.h:read("*a") end)
    if not ok then stop_following("read: "..tostring(chunk),true);return nil end
    if type(chunk)~="string" or chunk=="" then return nil end
    local text=reader.buf..chunk
    local cut=text:match(".*\n()")
    if not cut then reader.buf=text;return nil end
    reader.buf=text:sub(cut)
    return scan_text(text:sub(1,cut-1))
end
local function follow_open(name)
    close_follow()
    local f=io.open(POSE_DIR..name,"rb")
    if not f then return nil end
    reader.h,reader.name=f,name
    return follow_read()
end
local function read_follow()
    for _=1,3 do
        local rec,rot
        if reader.h then rec,rot=follow_read() else rec,rot=follow_open(reader.name) end
        if reader.mode~="follow" then return end
        if rec then parse_pose(rec) end
        if not rot then return end
        close_follow();reader.name=rot
    end
end
local function read_reopen()
    for _=1,2 do
        local text=read_file(reader.name)
        if not text then return end
        local rec,rot=scan_text(text)
        if rec then parse_pose(rec) end
        if rot and rot~=reader.name then reader.name=rot else return end
    end
end
-- Nothing new for 0.25 s: the newest record in either file.
local function look_both()
    local best,best_seq,best_name=nil,-1,nil
    for _,name in ipairs({POSE_A,POSE_B}) do
        local text=read_file(name)
        local rec=text and scan_text(text)
        local s=rec and seq_of(rec)
        if s and s>best_seq then best,best_seq,best_name=rec,s,name end
    end
    if not best or best_seq==pose.seq then
        reader.idle_until=counter+100
        if reader.mode=="follow" then stop_following();reader.hold=true end
        return
    end
    local following=reader.mode=="follow"
    local gap=best_seq-pose.seq
    reader.name=best_name
    parse_pose(best)
    if following and writer_mode==3 and gap>0 and gap<=200 then
        reader.misses=reader.misses+1
        record(string.format("pose file: the kept-open read handle missed records (%d)",reader.misses))
        if reader.misses>=3 then stop_following("records missed 3 times",true) else follow_open(best_name) end
    elseif following and writer_mode==3 then follow_open(best_name)
    elseif following then stop_following() end
end
local pose_logged=false
local function read_pose()
    if reader.mode=="follow" and writer_mode~=3 then stop_following() end
    if reader.mode=="reopen" and writer_mode==3 and reader.follow_ok and not reader.hold then
        reader.mode="follow";follow_open(reader.name)
    end
    if reader.mode=="follow" then read_follow() else read_reopen() end
    if counter-pose_seen_at>=25 and counter>=reader.idle_until then look_both() end
    if not pose_logged and pose.valid then
        pose_logged=true;record("first view pose record received (export writer mode "..tostring(writer_mode)..")")
    end
end

-- 10 Hz data file: sections @M (HMD contacts) and @S (status).
local function read_sections()
    local file=io.open(data_path,"r")
    if not file then return nil end
    local text=file:read("*a");file:close()
    if type(text)~="string" then return nil end
    local stamp=text:match("^F15DL2 ([%d%.]+)\n")
    local cut=text:find("F15DL2END ",1,true)
    if not stamp or not cut or text:sub(cut):match("^F15DL2END ([%d%.]+)")~=stamp then return nil end
    if stamp==last_stamp then return nil end
    last_stamp=stamp
    local sections={}
    for key,body in text:sub(1,cut-1):gmatch("@(%u)\n([^@]*)") do sections[key]=body end
    return sections
end
local function parse_contacts(body)
    if type(body)~="string" then return end
    local stamp,src,_,g=body:match("^F15HMD1 ([%d%.]+) (%-?%d+) (%d+) (%-?[%d%.]+)\n")
    if not stamp or not body:find("\nEND "..stamp,1,true) then return end
    local list={}
    local first=true
    for line in body:gmatch("[^\n]+") do
        if first then first=false
        elseif line:sub(1,4)~="END " then
            local v={}
            for s in line:gmatch("%S+") do v[#v+1]=tonumber(s) end
            if #v==12 or #v==14 then
                local ok=true
                for i=1,#v do if not v[i] or v[i]~=v[i] then ok=false end end
                if ok then
                    list[#list+1]={id=v[1],cls=v[2],lock=v[3],radar=v[4],num=v[5],rx=v[6],ry=v[7],rz=v[8],
                        vx=v[9],vy=v[10],vz=v[11],alt=v[12],tgo=v[13] or -1,act=v[14] or 0}
                end
            end
        end
    end
    contacts,contacts_t,source=list,tonumber(stamp),tonumber(src) or 2
    g_export=tonumber(g);if g_export and g_export<-50 then g_export=nil end
end
local function parse_status(body)
    if type(body)~="string" then return end
    status.at=counter
    local s=body:match("F15SNS2 [%d%.]+ %d+ %d+ %d+ %-?%d+ %-?%d+ (%-?%d+)")
    status.rmode=tonumber(s) or -1
    local t={};local line=body:match("TGT1 ([^\n]+)")
    if line then for x in line:gmatch("%S+") do t[#t+1]=tonumber(x) end end
    status.tgt=(t[2]==1 and t[10]==1) and 1 or 0 -- source 2 = track at the radar cursor, not a lock
    status.range=t[3] or -1;status.closure=t[8] or -99999
    local w={};line=body:match("WPN1 ([^\n]+)")
    if line then for x in line:gmatch("%S+") do w[#w+1]=tonumber(x) end end
    status.wvalid=w[2] or 0;status.n9,status.n7,status.n120,status.sel=w[3] or 0,w[4] or 0,w[5] or 0,w[7] or 0
    status.var=w[8] or 0
    -- TOF1 time pre_tof cur_tgo cur_tta in_flight (s, -1 none)
    local f={};line=body:match("TOF1 ([^\n]+)")
    if line then for x in line:gmatch("%S+") do f[#f+1]=tonumber(x) end end
    status.pre,status.ctgo,status.ctta=f[2] or -1,f[3] or -1,f[4] or -1
    -- BR1: bullseye to ownship (fields 5..7: valid, bearing, range NM)
    local b={};line=body:match("BR1 ([^\n]+)")
    if line then for x in line:gmatch("%S+") do b[#b+1]=tonumber(x) end end
    status.bul=(b[5]==1 and b[6] and b[7]) and {b[6],b[7]} or nil
    -- DLZ2 time valid raero rpi rtr rmin shoot scale (metres; scale = the
    -- radar's range setting, 0 unknown)
    local z={};line=body:match("DLZ2 ([^\n]+)")
    if line then for x in line:gmatch("%S+") do z[#z+1]=tonumber(x) end end
    local ok=#z==8 and z[2]==1
    if ok then for i=3,6 do if not z[i] or z[i]~=z[i] or z[i]<0 or z[i]>1e6 then ok=false end end end
    if ok and z[3]<=0 then ok=false end
    status.dlz=ok and {raero=z[3],rpi=z[4],rtr=z[5],rmin=z[6]} or nil
    status.shoot=(#z==8 and z[7]==1) and 1 or 0
    status.radar_scale=(#z==8 and z[8] and z[8]==z[8] and z[8]>=1852 and z[8]<1e6) and z[8] or nil
end

-- Geometry helpers (world frame vectors as 3 numbers).
local function dot(ax,ay,az,bx,by,bz) return ax*bx+ay*by+az*bz end
local function cross(ax,ay,az,bx,by,bz) return ay*bz-az*by,az*bx-ax*bz,ax*by-ay*bx end
local function q(v) return math.floor(v*10+0.5)/10 end -- 0.1 mrad steps

local function clear_world()
    for i=1,SLOTS do if slot[i].shown then slot[i].s:set(0);slot[i].shown=false end end
    td_v:set(0);loc_v:set(0);bs_v:set(0)
    D.VIS:set(0)
end

-- Everything that depends on the view pose, once per new pose record.
local candidates={}
local function project(age)
    local fx,fy,fz=pose.f[1],pose.f[2],pose.f[3]
    local ux,uy,uz=pose.u[1],pose.u[2],pose.u[3]
    local rx,ry,rz=cross(fx,fy,fz,ux,uy,uz)
    local ax,ay,az=pose.a[1],pose.a[2],pose.a[3]
    local bx,by,bz=pose.b[1],pose.b[2],pose.b[3]
    local zx,zy,zz=cross(ax,ay,az,bx,by,bz) -- aircraft right
    local cx,cy,cz=pose.c[1],pose.c[2],pose.c[3]
    -- Looking through the HUD?
    local hx,hy,hz=ax-TAN_HUD*bx,ay-TAN_HUD*by,az-TAN_HUD*bz
    local hn=math.sqrt(hx*hx+hy*hy+hz*hz);hx,hy,hz=hx/hn,hy/hn,hz/hn
    local in_hud=dot(fx,fy,fz,hx,hy,hz)>COS_HUD
    looking_through_hud=in_hud
    blocks:set((hmd_on and not in_hud) and 1 or 0)
    -- Line-of-sight heading (magnetic): aircraft magnetic heading plus the
    -- true-heading difference between the LOS and the nose.
    local mag=read("getMagneticHeading") or read("getHeading")
    if mag and (fx*fx+fz*fz)>1e-4 then
        local d=math.atan2(fz,fx)-math.atan2(az,ax)
        los_hdg:set(math.floor((mag+d)*DEG%360+0.5)%360)
    end
    -- Head angles relative to the aircraft (cockpit blanking, DIAG).
    local hy_rel=math.atan2(dot(fx,fy,fz,zx,zy,zz),dot(fx,fy,fz,ax,ay,az))
    local hp_rel=math.asin(math.max(-1,math.min(1,dot(fx,fy,fz,bx,by,bz))))
    pose.head_az,pose.head_el=hy_rel,hp_rel
    -- Looking down into the cockpit (instrument panel, consoles): blank all.
    local az_deg=math.abs(hy_rel)*DEG
    looking_into_cockpit=H.cockpit_blank==1 and az_deg<=90 and hp_rel*DEG<-(H.cockpit_el0+H.cockpit_slope*az_deg)
    cockpit:set(looking_into_cockpit and 1 or 0)
    local t=pose.t
    local range_m=H.ranges[range_index]*1852
    local n=0
    local td=nil
    for _,c in ipairs(contacts) do
        local dt=math.max(-0.2,math.min(1.5,t-(contacts_t or t)))
        local dx,dy,dz=c.rx+c.vx*dt-cx,c.ry+c.vy*dt-cy,c.rz+c.vz*dt-cz
        local d=math.sqrt(dx*dx+dy*dy+dz*dz)
        if d>1 then
            local f=dot(dx,dy,dz,fx,fy,fz)
            if c.lock==1 and not td then
                td={c=c,dx=dx,dy=dy,dz=dz,d=d,f=f,r=dot(dx,dy,dz,rx,ry,rz),u=dot(dx,dy,dz,ux,uy,uz)}
            elseif f>=d*COS_FOV then
                local keep=c.lock>0 or (c.cls==3 and d<=320*1852) or d<=range_m
                if keep and declutter>=1 and c.radar==0 and c.cls~=3 and c.lock==0 then keep=false end
                if keep and declutter>=2 then keep=false end
                if keep then
                    n=n+1
                    local e=candidates[n]
                    if not e then e={};candidates[n]=e end
                    e.c,e.d=c,d
                    e.x=1000*dot(dx,dy,dz,rx,ry,rz)/f+H.bias_x
                    e.y=1000*dot(dx,dy,dz,ux,uy,uz)/f+H.bias_y
                end
            end
        end
    end
    for i=n+1,#candidates do candidates[i]=nil end
    if n>SLOTS then table.sort(candidates,function(p,r) return p.d<r.d end) end
    local shown=math.min(n,SLOTS)
    for i=1,SLOTS do
        local s=slot[i]
        local e=candidates[i]
        if i<=shown then
            local c=e.c
            local sym=(c.cls==2 and 1) or (c.cls==1 and 2) or (c.cls==3 and 4) or 3
            s.s:set(sym);s.d:set((c.radar==1 or c.lock>0) and 0 or 1)
            s.x:set(q(e.x));s.y:set(q(e.y))
            s.r:set(math.floor(e.d/1852+0.5))
            s.a:set(math.max(0,math.floor(c.alt*3.28084/1000+0.5)))
            s.n:set(c.num or 0)
            s.t:set(c.tgo>=0 and math.floor(c.tgo+0.5) or (c.tgo<=-2 and -2 or -1));s.ta:set(c.act==1 and 1 or 0)
            s.shown=true
        elseif s.shown then s.s:set(0);s.shown=false end
    end
    D.VIS:set(shown)
    -- Locked target: TD box inside the HMD field of view, locator line outside.
    if td then
        local inside=td.f>=td.d*COS_FOV
        local hud_has=dot(td.dx,td.dy,td.dz,hx,hy,hz)>td.d*COS_HUD_TD
        if inside then
            td_x:set(q(1000*td.r/td.f+H.bias_x));td_y:set(q(1000*td.u/td.f+H.bias_y))
            td_r:set(math.floor(td.d/1852*10+0.5)/10)
            td_f:set((td.c.cls==1 or td.c.cls==3) and 1 or 0)
            td_t:set(td.c.tgo>=0 and math.floor(td.c.tgo+0.5) or (td.c.tgo<=-2 and -2 or -1));td_ta:set(td.c.act==1 and 1 or 0)
            td_sh:set(status.shoot==1 and 1 or 0)
            td_v:set((hud_has and not diag_on) and 0 or 1)
            loc_v:set(0)
        else
            td_v:set(0)
            local ang=math.atan2(td.u,td.r)
            local rot=ang-math.pi/2
            if rot<=-math.pi then rot=rot+2*math.pi end
            loc_rot:set(rot)
            local off=math.acos(math.max(-1,math.min(1,td.f/td.d)))*DEG
            loc_deg:set(math.floor(off+0.5))
            loc_v:set(1)
        end
    else td_v:set(0);loc_v:set(0) end
    -- DIAG: aircraft nose line, to compare with the HUD.
    if diag_on then
        local f=dot(ax,ay,az,fx,fy,fz)
        if f>=COS_FOV then
            bs_x:set(q(1000*dot(ax,ay,az,rx,ry,rz)/f+H.bias_x));bs_y:set(q(1000*dot(ax,ay,az,ux,uy,uz)/f+H.bias_y))
            bs_v:set(1)
        else bs_v:set(0) end
        D.HY:set(math.floor(hy_rel*DEG*10+0.5)/10);D.HP:set(math.floor(hp_rel*DEG*10+0.5)/10)
        D.AGE:set(math.floor(age*1000+0.5))
    else bs_v:set(0) end
end

-- Range bar scale, as on FC3's HUD: the top is the radar's range setting
-- (LoGetSightingSystemInfo().scale.distance; the HUD's AIM-7/AIM-120 scale
-- "corresponds to the radar's current range setting"), 10 NM with an AIM-9
-- selected (the HUD's AIM-9 scale). Without the radar's setting, or with
-- dlz_scale_mode = 0: the smallest of 5/10/20/40/80/160 NM that holds 1.15 x
-- RAERO, stepping down only once the next smaller one holds it with 5 % to
-- spare, so it does not flicker at a boundary. A mark beyond the top is not
-- drawn; the target caret stops at the top.
-- Shown whenever FC3 hands out a launch zone for the primary target: it
-- computes one only for the selected missile, as on the HUD, so the selected
-- station (LoGetPayloadInfo) is not needed for it.
-- Why it is not shown, logged on change (not the HUD blanking, which follows
-- every head movement; at most 120 lines) and summed per minute; while
-- shown, the raw numbers every 10 s (at most 120 lines) to compare with the
-- HUD in flight.
local DLZ_SCALES={5,10,20,40,80,160}
local SCALE_SRC={auto=0,radar=1,["AIM-9"]=2}
local dlz_scale,dlz_auto,dlz_src=nil,nil,nil
local dlz_why,dlz_lines,dlz_next=nil,0,-1
local dlz_data_lines,dlz_data_next=0,-1
local dlz_time={}
local function dlz_pick(z)
    local sel=status.wvalid==1 and status.sel or 0
    if H.dlz_scale_mode==1 then
        if sel==1 then return 10,"AIM-9" end
        if status.radar_scale then return math.max(1,math.floor(status.radar_scale/1852+0.5)),"radar" end
    end
    local need=1.15*z.raero/1852
    local pick=DLZ_SCALES[#DLZ_SCALES]
    for _,v in ipairs(DLZ_SCALES) do if v>=need then pick=v;break end end
    if not dlz_auto or pick>dlz_auto or need<=dlz_auto/2*0.95 then dlz_auto=pick end
    return dlz_auto,"auto"
end
local DLZ_ORDER={"shown","through the HUD","looking into the cockpit","no locked target","no launch zone","no target range","no status data","HMD off"}
local function dlz_reason()
    if not hmd_on then return "HMD off" end
    if counter-(status.at or -1000)>100 then return "no status data" end
    if status.tgt~=1 then return "no locked target" end
    if not status.dlz then return "no launch zone" end
    if status.range<0 then return "no target range" end
    return "shown"
end
local function dlz_note(why)
    local shown=why
    if why=="shown" then
        if looking_into_cockpit then shown="looking into the cockpit" elseif looking_through_hud then shown="through the HUD" end
    end
    dlz_time[shown]=(dlz_time[shown] or 0)+0.05
    if why~=dlz_why and dlz_lines<120 and counter>=dlz_next then
        dlz_lines,dlz_next=dlz_lines+1,counter+50
        local z=status.dlz
        record(string.format("range bar: %s (target %s, range %.1f NM, zone %s, selected %d, radar mode %d, radar range %s)",
            why=="shown" and "shown" or "hidden: "..why,status.tgt==1 and "locked" or "none",status.range>=0 and status.range/1852 or -1,
            z and string.format("%.1f/%.1f/%.1f/%.1f NM",z.raero/1852,z.rpi/1852,z.rtr/1852,z.rmin/1852) or "-",
            status.wvalid==1 and status.sel or -1,status.rmode or -1,
            status.radar_scale and string.format("%.0f NM",status.radar_scale/1852) or "unknown"))
        dlz_why=why
    end
end
-- Raw numbers every 10 s while shown: own altitude and Mach, the target,
-- FC3's zone and the scale in use.
local function dlz_data(z,scale)
    if dlz_data_lines>=120 or counter<dlz_data_next then return end
    dlz_data_lines,dlz_data_next=dlz_data_lines+1,counter+1000
    local alt,m=read("getBarometricAltitude"),read("getMachNumber")
    record(string.format("range bar data: own %.0f ft Mach %.2f; target %.1f NM closing %.0f kt; RAERO %.1f RPI %.1f RTR %.1f RMIN %.1f NM; scale %d NM (%s); shoot %d",
        alt and alt*3.28084 or -1,m or -1,status.range/1852,status.closure>-99000 and status.closure*1.943844 or 0,
        z.raero/1852,z.rpi/1852,z.rtr/1852,z.rmin/1852,scale,dlz_src or "?",status.shoot or 0))
end
local function dlz_summary()
    local parts={}
    for _,k in ipairs(DLZ_ORDER) do
        if (dlz_time[k] or 0)>=0.05 then parts[#parts+1]=string.format("%s %.0f s",k,dlz_time[k]) end
    end
    dlz_time={}
    return #parts>0 and table.concat(parts,", ") or "-"
end
local function dlz_update()
    local z=status.dlz
    local why=dlz_reason()
    dlz_note(why)
    if why~="shown" then dlz_v:set(0);return end
    local scale,src=dlz_pick(z)
    if src~=dlz_src and dlz_lines<120 then
        dlz_lines=dlz_lines+1
        record(string.format("range bar scale: %d NM (%s)",scale,src=="radar" and "the radar's range setting, as the HUD" or
            (src=="AIM-9" and "AIM-9 selected, as the HUD" or "automatic, 1.15 x RAERO")))
    end
    dlz_scale,dlz_src=scale,src
    local S=scale*1852
    local function y(r) return math.floor(math.max(0,math.min(1,r/S))*H.dlz_height*10+0.5)/10 end
    local function on_scale(r) return r<=S*1.001 and 1 or 0 end
    dlz_s:set(scale);dlz_mid:set(scale/2)
    dlz_ymin:set(y(z.rmin));dlz_ytr:set(y(math.max(z.rmin,z.rtr)));dlz_ypi:set(y(z.rpi));dlz_ymax:set(y(z.raero))
    dlz_vmin:set(on_scale(z.rmin));dlz_vpi:set(on_scale(z.rpi));dlz_vmax:set(on_scale(z.raero))
    dlz_ytgt:set(y(status.range))
    dlz_shoot:set(status.shoot)
    dlz_v:set(1)
    dlz_data(z,scale)
end

local function blocks_update()
    local v=read("getIndicatedAirSpeed");if v then ias:set(math.floor(v*1.943844+0.5)) end
    -- AOA in F-15 cockpit units, as the HUD and the AOA gauge show it
    -- (DCS F-15C: units = degrees + 10)
    v=read("getAngleOfAttack");if v then aoa:set(math.floor((v*DEG+10)*10+0.5)/10) end
    v=read("getBarometricAltitude")
    if v then
        -- Thousands large, the rest small (18680 = 18 + 680); under 1000 ft one number.
        local ft=math.max(0,math.floor(v*3.28084/10+0.5)*10)
        if ft>=1000 then alt_low:set(0);alt_k:set(math.floor(ft/1000));alt_h:set(ft%1000)
        else alt_low:set(1);alt_s:set(ft) end
    end
    v=read("getMachNumber");if v then mach:set(math.floor(v*100+0.5)/100) end
    v=g_export -- LoGetAccelerationUnits().y via the data file, in G
    if v then
        gload:set(math.floor(v*10+0.5)/10)
        if not gmax or v>gmax then gmax=v end
        gmax_p:set(math.floor(gmax*10+0.5)/10)
    end
    v=read("getMagneticHeading") or read("getHeading")
    if v then hdg:set(math.floor(v*DEG%360+0.5)%360) end
    mode:set(status.rmode)
    local sel=status.wvalid==1 and status.sel or 0
    wsel:set(sel);wcnt:set((sel==1 and status.n9) or (sel==2 and status.n7) or (sel==3 and status.n120) or 0)
    wvar:set(sel>0 and status.var or 0)
    -- Status older than 1 s (export stopped): no target block, no range bar.
    if counter-(status.at or -1000)>100 then status.tgt=0;status.dlz=nil end
    local valid=status.tgt==1 and status.range>=0
    tgt:set(valid and 1 or 0)
    ase:set(sel==3 and (valid and 2 or 1) or 0)
    cross_p:set(sel==3 and 0 or 1)
    -- Time line: our earliest missile at the current target (to impact, and to
    -- active), else the time of flight for a launch now (estimates).
    if valid and status.ctgo>=0 then
        tofm:set(2);tof:set(math.floor(status.ctgo+0.5))
        tta:set(status.ctta>=0 and math.floor(status.ctta+0.5) or -1)
    elseif valid and status.ctgo<=-2 then
        tofm:set(3);tta:set(-1) -- our missile in flight at it, no time in the estimate
    elseif valid and status.pre>=0 and sel>=1 then
        tofm:set(1);tof:set(math.floor(status.pre+0.5));tta:set(-1)
    else tofm:set(0);tta:set(-1) end
    if status.bul then bul_v:set(1);bul_b:set(status.bul[1]);bul_r:set(math.floor(status.bul[2]+0.5)) else bul_v:set(0) end
    dlz_update()
    if valid then
        trng:set(math.floor(status.range/1852*10+0.5)/10)
        vc:set(status.closure>-99000 and math.floor(status.closure*1.943844+0.5) or 0)
    end
end

local function refresh_switches()
    on:set(hmd_on and 1 or 0)
    diag:set((hmd_on and diag_on) and 1 or 0)
end

make_default_activity(DT)
function post_initialize()
    counter=0;hmd_on=true;range_index=H.default_range;declutter=0;diag_on=false
    pose.seq=-1;pose.valid=false;pose_seen_at=-1000;contacts={};contacts_t=nil;last_stamp=nil
    svc.at=-1000;note_until=0
    acquire()
    for _,c in pairs(CMD) do dev:listen_command(c) end
    dev:listen_command(SVC_H);dev:listen_command(SVC_V)
    world:set(0);blocks:set(1);cockpit:set(0);note:set(0);clear_world()
    dlz_v:set(0);dlz_x0:set(0);dlz_scale,dlz_auto,dlz_src=nil,nil,nil;status.dlz=nil;status.shoot=0;status.radar_scale=nil
    gmax=nil;status.ctgo,status.pre,status.ctta=-1,-1,-1;tofm:set(0);ase:set(0);cross_p:set(1);alt_s:set(0);alt_low:set(0)
    refresh_switches()
    record(string.format("device initialized v%s; device=111 commands=32440-32443; fov %g deg, range %d NM, size x%.2f, range bar scale %s%s",
        H.version,H.contact_fov,H.ranges[range_index],H.scale,H.dlz_scale_mode==1 and "radar" or "automatic",
        #H.user_fields>0 and ("; hmd_user.lua: "..table.concat(H.user_fields,",")) or ""))
end

local svc_logged=false
function SetCommand(command,value)
    if command==SVC_H or command==SVC_V then
        if command==SVC_H then svc.h=value else svc.v=value end
        svc.at=counter
        if not svc_logged then svc_logged=true;record(string.format("simulator head angles (2142/2143) received: %g",value)) end
        return
    end
    if value<=0.5 then return end -- key release
    if command==CMD.ONOFF then
        hmd_on=not hmd_on
        if not hmd_on then clear_world();world:set(0) end
        record("HMD "..(hmd_on and "on" or "off"))
    elseif command==CMD.RANGE then
        range_index=range_index%#H.ranges+1;show_note(1,H.ranges[range_index])
    elseif command==CMD.DCLT then
        declutter=(declutter+1)%3;show_note(2,declutter)
    elseif command==CMD.DIAG then
        diag_on=not diag_on
    end
    refresh_switches()
end

function update()
    local c0=clock()
    counter=counter+1
    if counter%20==1 then acquire() end
    if counter%10==0 then
        local sections=read_sections()
        if sections then parse_contacts(sections.M);parse_status(sections.S) end
        D.ROWS:set(#contacts);D.SRC:set(source)
    end
    -- A pose is fresh while new records keep arriving (at least one per
    -- frame; frames longer than 0.5 s of model time do not happen in flight).
    -- Time is not compared across the two Lua states, only counted here.
    local seq=pose.seq
    read_pose()
    local age=(counter-pose_seen_at)*DT
    local fresh=pose.valid and age<0.5
    local state=fresh and 1 or (pose.seq<0 and 0 or (pose.valid and 2 or 3))
    if state~=last_pose_state then
        record("view pose state "..state.." (0 none, 1 ok, 2 stale, 3 outside the cockpit or no camera)")
        last_pose_state=state
    end
    if pose.sign~=last_sign and pose.valid then record("Bank sign from export "..tostring(pose.sign));last_sign=pose.sign end
    if counter-pose_rate_t0>=100 then pose_rate=pose_rate_n;pose_rate_n=0;pose_rate_t0=counter end
    if hmd_on and fresh then
        world:set(1)
        if pose.seq~=seq then project(age) end
    else
        world:set(0);cockpit:set(0)
        looking_through_hud,looking_into_cockpit=false,false
        if hmd_on then blocks:set(1) else blocks:set(0) end
        clear_world()
        pose.head_az=nil
    end
    if counter%25==0 then flash:set((counter/25)%2) end
    if counter%5==0 then blocks_update() end
    if note_until>0 and counter>=note_until then note:set(0);note_until=0 end
    if diag_on and counter%10==0 then
        D.POSE:set(state);D.RATE:set(pose_rate);D.SIGN:set(pose.sign or 0)
        local fresh_svc=counter-svc.at<30
        D.SVC:set(fresh_svc and 1 or 0)
        D.SY:set(math.floor(-svc.h*10+0.5)/10);D.SP:set(math.floor(svc.v*10+0.5)/10)
        D.READ:set(reader.mode=="follow" and 1 or 2);D.WM:set(writer_mode);D.MISS:set(reader.misses)
        local z=status.dlz
        local function nm(v) return z and math.floor(v/1852*10+0.5)/10 or -1 end
        D.DZA:set(nm(z and z.raero));D.DZP:set(nm(z and z.rpi));D.DZT:set(nm(z and z.rtr));D.DZM:set(nm(z and z.rmin))
        D.DZS:set(z and dlz_scale or -1);D.DZW:set(z and dlz_src and SCALE_SRC[dlz_src] or -1)
    end
    local spent=(clock()-c0)*1000
    perf_t,perf_n=perf_t+spent,perf_n+1
    if spent>perf_max then perf_max=spent end
    perf_next=perf_next or counter+6000
    if counter>=perf_next then
        record(string.format("perf: %.2f ms per second (max %.2f ms per update), %d parameter writes per second, pose %d per second (%s read, export writer mode %d, %d missed), state %d, head angles 2142/2143 %s",
            perf_t/60,perf_max,math.floor(writes/60+.5),pose_rate,reader.mode,writer_mode,reader.misses,last_pose_state or -1,svc_logged and "seen" or "never"))
        record("range bar, last 60 s: "..dlz_summary())
        perf_t,perf_n,perf_max,writes,perf_next=0,0,0,0,counter+6000
    end
end
need_to_be_closed=false
