-- HMD end to end: export side (pose record + @M section) -> HMD cockpit
-- device -> parameters, checked against projections computed here
-- independently from the scenario geometry.
-- usage: lua5.1 sim_hmd.lua <outdir for params_hmd_*.json>
SCENARIO='tws'
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
local outdir=arg[1] or (os.getenv('F15_ROOT') or '..')..'/sim'
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
local NM,FT,RAD,DEG=1852,0.3048,math.pi/180,180/math.pi
local DECL=6*RAD

-- World model ---------------------------------------------------------------
local W={heading=70*RAD,pitch=0.02,bank=0,bank_report=1,own0={x=0,y=25000*FT,z=0},speed=250,
    head_yaw=0,head_pitch=0,head_roll=0,cam_far=false,moving=false,station=3,locks='tws',dlz=nil,shoot=false}
local base_pos={}
for id,o in pairs(SIM.objects) do base_pos[id]={x=o.Position.x,y=o.Position.y,z=o.Position.z} end
local function v3(x,y,z) return {x=x,y=y,z=z} end
local function add(a,b,k) return v3(a.x+b.x*k,a.y+b.y*k,a.z+b.z*k) end
local function dot(a,b) return a.x*b.x+a.y*b.y+a.z*b.z end
local function cross(a,b) return v3(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x) end
local function own_vel() return W.moving and v3(W.speed*math.cos(W.heading),0,W.speed*math.sin(W.heading)) or v3(0,0,0) end
local function own_pos() return add(W.own0,own_vel(),SIM.t) end
local function obj_vel(id)
    if not W.moving or id==1 then return v3(0,0,0) end
    local h=SIM.objects[id].Heading
    return v3(240*math.cos(h),0,240*math.sin(h))
end
local function obj_pos(id)
    if id==1 then return own_pos() end
    if id==309 then -- 3 NM ahead-left of the moving ownship at t=0, crossing at 300 m/s
        local o=own_pos();local h=W.heading-25*RAD
        local p=v3(o.x+3*NM*math.cos(h),o.y+300,o.z+3*NM*math.sin(h))
        local c=SIM.objects[309].Heading
        return W.moving and add(p,v3(300*math.cos(c),0,300*math.sin(c)),SIM.t-(W.t309 or 0)) or p
    end
    return add(base_pos[id],obj_vel(id),SIM.t)
end
-- Aircraft axes, true convention (positive bank = right roll).
local function aircraft_axes()
    local h,p,b=W.heading,W.pitch,W.bank
    local A=v3(math.cos(p)*math.cos(h),math.sin(p),math.cos(p)*math.sin(h))
    local U0=v3(-math.sin(p)*math.cos(h),math.cos(p),-math.sin(p)*math.sin(h))
    local R0=v3(-math.sin(h),0,math.cos(h))
    local B=add(v3(U0.x*math.cos(b),U0.y*math.cos(b),U0.z*math.cos(b)),R0,math.sin(b))
    return A,B,cross(A,B)
end
local function camera()
    local A,B,Z=aircraft_axes()
    local y,p=W.head_yaw,W.head_pitch
    local H=add(v3(A.x*math.cos(y),A.y*math.cos(y),A.z*math.cos(y)),Z,math.sin(y))
    local F=add(v3(H.x*math.cos(p),H.y*math.cos(p),H.z*math.cos(p)),B,math.sin(p))
    local R=add(v3(A.x*-math.sin(y),A.y*-math.sin(y),A.z*-math.sin(y)),Z,math.cos(y))
    local U=cross(R,F)
    if W.head_roll~=0 then
        local r=W.head_roll
        R,U=add(v3(R.x*math.cos(r),R.y*math.cos(r),R.z*math.cos(r)),U,-math.sin(r)),add(v3(U.x*math.cos(r),U.y*math.cos(r),U.z*math.cos(r)),R,math.sin(r))
    end
    local pos=add(add(own_pos(),A,5),B,1)
    if W.cam_far then pos=add(pos,A,-200) end
    return F,U,R,pos
end
-- Expected helmet position (mrad) and angle off the line of sight (deg).
local function expect(p)
    local F,U,R,pos=camera()
    local d=v3(p.x-pos.x,p.y-pos.y,p.z-pos.z)
    local f=dot(d,F);local n=math.sqrt(dot(d,d))
    return 1000*dot(d,R)/f,1000*dot(d,U)/f,math.acos(f/n)*DEG,n
end

-- Export API stubs (fresh tables on every call, like DCS) --------------------
local function copy_obj(id)
    local o=SIM.objects[id];if not o then return nil end
    local p=obj_pos(id)
    return {Name=o.Name,CoalitionID=o.CoalitionID,GroupName=o.GroupName,UnitName=o.UnitName,Type=o.Type,
        Position=v3(p.x,p.y,p.z),Heading=o.Heading,Flags=o.Flags}
end
function LoGetObjectById(id) return copy_obj(id) end
function LoGetWorldObjects() local t={};for id in pairs(SIM.objects) do t[id]=copy_obj(id) end;return t end
function LoGetSelfData()
    local p=own_pos()
    return {Name='F-15C',CoalitionID=2,GroupName='Eagle-1',Heading=W.heading,Pitch=W.pitch,Bank=W.bank*W.bank_report,Position=v3(p.x,p.y,p.z)}
end
function LoGetMagneticYaw() return W.heading-DECL end
function LoGetVectorVelocity() local v=own_vel();return v3(v.x,v.y,v.z) end
function LoGetAccelerationUnits() return {x=0,y=1.3,z=0} end
function LoGetCameraPosition()
    local F,U,R,pos=camera()
    return {x=F,y=U,z=R,p=pos}
end
local function record(id,flags)
    local p,o=obj_pos(id),own_pos()
    local dx,dz=p.x-o.x,p.z-o.z
    local v=obj_vel(id)
    return {ID=id,distance=math.sqrt(dx*dx+dz*dz),fim=math.atan2(dz,dx)-W.heading,fin=0.01,flags=flags,
        course=SIM.objects[id].Heading,position={p=v3(p.x,p.y,p.z)},convergence_velocity=480,velocity=v3(v.x,v.y,v.z)}
end
function LoGetTargetInformation() return {record(301,2),record(302,2),record(303,2),record(402,2)} end
function LoGetLockedTargetInformation()
    if W.locks=='none' then return {} end
    if W.locks=='fc3' then
        -- As the F-15C hands out TWS-designated targets (0.9.11 dcs.log): every
        -- record with the same flags (0x08), each with its own launch zone, in
        -- designation order.
        local function z(id,ra) return {target=record(id,8),DLZ={RAERO=ra,RPI=ra*0.8,RTR=ra*0.35,RMIN=900}} end
        return {W.dlz and {target=record(301,8),DLZ=W.dlz} or record(301,8),z(302,72000),z(303,47000)}
    end
    local primary=W.dlz and {target=record(301,2+8),DLZ=W.dlz} or record(301,2+8)
    return {primary,{target=record(302,2+32),DLZ={}}}
end
local sight_base=LoGetSightingSystemInfo
-- W.radar_nm: the radar's range setting (nil: the scenario's 40 NM, false: none).
function LoGetSightingSystemInfo()
    local s=sight_base();s.LaunchAuthorized=W.shoot
    if W.radar_nm==false then s.scale=nil
    elseif W.radar_nm then s.scale={distance=W.radar_nm*NM,azimuth=type(s.scale)=='table' and s.scale.azimuth or math.rad(60)} end
    return s
end
local payload_base=LoGetPayloadInfo
-- W.fired AIM-120 launched from stations 3, 4, ... (their counts at 0).
function LoGetPayloadInfo()
    local p=payload_base();p.CurrentStation=W.station
    -- each launch empties the next AIM-120 station (3, 4, 8, 9 in the scenario)
    local left=W.fired or 0
    for _,st in ipairs(p.Stations) do if left>0 and st.weapon and st.weapon.level4==100 then st.count=0;left=left-1 end end
    return p
end

-- Cockpit API stubs ------------------------------------------------------------
PARAMS={}
local written={}
function get_param_handle(name)
    return {set=function(_,v) PARAMS[name]=v;written[name]=true end,get=function() return PARAMS[name] or 0 end}
end
local listened={}
function GetSelf() return {listen_command=function(_,c) listened[c]=true end} end
local activity
function make_default_activity(dt) activity=dt end
function get_base_data()
    return {getMagneticHeading=function() return W.heading-DECL end,getHeading=function() return W.heading end,
        getBarometricAltitude=function() return own_pos().y end,getIndicatedAirSpeed=function() return 300/1.943844 end,
        getAngleOfAttack=function() return 4.2*RAD end,getMachNumber=function() return 0.87 end}
end

-- Pose-file I/O variants (HMD_IO). Every open of a pose file is counted.
--   normal    real files (Lua 5.1 handles: flush, setvbuf, seek)
--   dcs       handles without seek and setvbuf, as DCS 2.9's export Lua has
--             no file:seek: the record stream works through flush
--   vbuf      no seek and no flush: the stream needs setvbuf('no')
--   nobuf     no seek, flush or setvbuf: the export writes by reopening
--   lostflush flush does nothing: the read-back check fails, the export
--             falls back to reopening
--   sticky    a read handle never sees data added after its first read (no
--             clearerr): the device misses records, gives up following after
--             3 misses and reads by reopening
local IO_MODE=os.getenv('HMD_IO') or 'normal'
local pose_opens=0
do
    local real_open=io.open
    io.open=function(path,mode)
        local is_pose=tostring(path):find('F15DL_pose_v2',1,true)~=nil
        if is_pose then pose_opens=pose_opens+1 end
        local f,err=real_open(path,mode)
        if not f or not is_pose or IO_MODE=='normal' then return f,err end
        local proxy,reads={},0
        function proxy:write(...) local ok,e=f:write(...);if ok then return proxy end;return nil,e end
        function proxy:read(...)
            reads=reads+1
            if IO_MODE=='sticky' and reads>1 then return '' end
            return f:read(...)
        end
        function proxy:close() return f:close() end
        if IO_MODE=='dcs' or IO_MODE=='sticky' then function proxy:flush() return f:flush() end
        elseif IO_MODE=='lostflush' then function proxy:flush() return true end end
        if IO_MODE=='vbuf' then function proxy:setvbuf(...) return f:setvbuf(...) end end
        return proxy
    end
end
local STREAM=IO_MODE=='normal' or IO_MODE=='dcs' or IO_MODE=='vbuf' or IO_MODE=='sticky'
local logs=S.WRITEDIR..'Logs/'
-- Stale pose files from an earlier session (the export empties both when it starts).
S.write(logs..'F15DL_pose_v2a.txt','F15POSE1 900000 5000.000 0 3\n')
S.write(logs..'F15DL_pose_v2b.txt','F15POSE1 899999 4999.990 0 3\n')
os.remove(logs..'F15DL_data_v2.txt')
F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil;LuaExportStop=nil
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/f15dl_export.lua')
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/Systems/hmd_device.lua')
post_initialize()
update();update() -- the cockpit may start before the export writes its first record
check('activity 0.01 s, listens to 32440-32443 and 2142/2143 (no AIM-9 cue 32444)',activity==0.01 and listened[32440] and listened[32443]
    and not listened[32444] and listened[2142] and listened[2143])
local CMD={onoff=32440,range=32441,dclt=32442,diag=32443}
local function key(name) SetCommand(CMD[name],1);SetCommand(CMD[name],0) end
local FRAME=0.01
local function frames(n,each)
    for _=1,n do
        SIM.t=SIM.t+FRAME
        LuaExportAfterNextFrame()
        if each then each() end
        update()
    end
end
local function P(name) return PARAMS['F15HMD_'..name] end
local function slots()
    local list={}
    for i=1,32 do if (P('C'..i..'_S') or 0)>0 then
        list[#list+1]={i=i,s=P('C'..i..'_S'),d=P('C'..i..'_D'),x=P('C'..i..'_X'),y=P('C'..i..'_Y'),r=P('C'..i..'_R'),a=P('C'..i..'_A'),n=P('C'..i..'_N')}
    end end
    return list
end
local function near(list,x,y,tol)
    for _,s in ipairs(list) do if math.abs(s.x-x)<tol and math.abs(s.y-y)<tol then return s end end
end
-- Parameters of a view, plus where the aircraft really are (for the preview).
local function save(name)
    S.write(outdir..'/params_hmd_'..name..'.json',S.json(PARAMS))
    local truth={}
    local F=camera()
    for id,o in pairs(SIM.objects) do
        if id~=1 and o.Type.level1==1 then
            local x,y,off=expect(obj_pos(id))
            if off<60 and math.abs(x)<900 and math.abs(y)<600 then truth[#truth+1]={id=id,x=x,y=y,name=o.Name} end
        end
    end
    S.write(outdir..'/truth_hmd_'..name..'.json',S.json(truth))
end

-- 1. Pose record ---------------------------------------------------------------
local A_NAME,B_NAME='F15DL_pose_v2a.txt','F15DL_pose_v2b.txt'
local function newest()
    local best,best_seq=nil,-1
    for _,n in ipairs({A_NAME,B_NAME}) do
        for line in (S.read(logs..n) or ''):gmatch('[^\n]+') do
            local q=tonumber(line:match('^F15POSE1 (%d+) '))
            if q and q>best_seq then best,best_seq=line,q end
        end
    end
    return best,best_seq
end
local function count_lines(text,prefix) local n=0;for line in text:gmatch('[^\n]+') do if line:sub(1,#prefix)==prefix then n=n+1 end end;return n end
SIM.t=0
W.head_yaw,W.head_pitch=-28*RAD,1*RAD
frames(60)
local rec,seq1=newest()
local v={};for x in (rec or ''):gmatch('%S+') do v[#v+1]=x end
check('pose record: F15POSE1 seq t valid + 15 numbers + sign + writer mode '..(STREAM and '3 (stream)' or '2 (reopen)'),
    v[1]=='F15POSE1' and v[4]=='1' and #v==21 and v[20]=='1' and v[21]==(STREAM and '3' or '2'))
local f=v3(tonumber(v[5]),tonumber(v[6]),tonumber(v[7]));local u=v3(tonumber(v[8]),tonumber(v[9]),tonumber(v[10]))
check('pose vectors unit and perpendicular',math.abs(dot(f,f)-1)<1e-5 and math.abs(dot(u,u)-1)<1e-5 and math.abs(dot(f,u))<1e-5)
frames(1)
local _,seq2=newest()
check('one pose record per frame (sequence +1)',seq2==seq1+1)
check('camera offset 5.1 m from the aircraft in the record',math.abs(math.sqrt(tonumber(v[17])^2+tonumber(v[18])^2+tonumber(v[19])^2)-math.sqrt(26))<0.02)
local ta,tb=S.read(logs..A_NAME) or '',S.read(logs..B_NAME) or ''
check('stale records of an earlier session are gone from both files',not ta:find('F15POSE1 9000',1,true) and not tb:find('F15POSE1 8999',1,true))
if STREAM then
    check('stream: 61 records = 32 in file a ending with the rotation line, 29 in file b',count_lines(ta,'F15POSE1 ')==32
        and ta:sub(-#('F15POSEROT '..B_NAME..'\n'))=='F15POSEROT '..B_NAME..'\n' and count_lines(tb,'F15POSE1 ')==29 and not tb:find('F15POSEROT',1,true))
else
    check('reopen: file a holds exactly the newest record',ta:match('^F15POSE1 [^\n]+\n$')~=nil and ta:find('F15POSE1 '..seq2..' ',1,true)==1)
end

-- 2. HMD section -----------------------------------------------------------------
local data=S.read(logs..'F15DL_data_v2.txt')
local body=data:match('@M\n([^@]*)')
check('data file has the @M section, framed',body and body:match('^F15HMD1 [%d%.]+ 1 %d+ 1%.30\n') and body:find('\nEND ',1,true))
local rows={}
local widths={}
for line in body:gmatch('[^\n]+') do local r={};for s in line:gmatch('%S+') do r[#r+1]=tonumber(s) end;if #r==14 then rows[#rows+1]=r end;widths[#r]=true end
check('rows carry 14 fields (tgo -1, active 0 without missiles)',rows[1] and rows[1][13]==-1 and rows[1][14]==0 and not widths[12])
check('primary lock first (id 301, lock 1, radar), then TWS 302',rows[1][1]==301 and rows[1][3]==1 and rows[1][4]==1 and rows[2][1]==302 and rows[2][3]==2)
local ids={};for _,r in ipairs(rows) do ids[r[1]]=r end
check('ships, ground units and ownship not in the HMD rows',not ids[581] and not ids[591] and not ids[511] and not ids[1])
check('flight members class 3 with numbers 2-4',ids[101] and ids[101][2]==3 and ids[101][5]==2 and ids[102][5]==3 and ids[103][5]==4)
check('world-only contact 304 dotted (radar 0), 303 radar',ids[304] and ids[304][4]==0 and ids[303][4]==1)
local o=own_pos();local p301=obj_pos(301)
check('row 301 relative position exact',math.abs(ids[301][6]-(p301.x-o.x))<0.2 and math.abs(ids[301][7]-(p301.y-o.y))<0.2 and math.abs(ids[301][8]-(p301.z-o.z))<0.2)

-- 3. View A: 28 deg left, 1 deg up -------------------------------------------------
frames(20)
if IO_MODE~='normal' then frames(300) end -- time for the reader to notice and fall back
local ex,ey,eoff=expect(obj_pos(301))
check(string.format('A: TD box on 301 (%.1f, %.1f mrad, %.1f deg off the LOS) within 0.3 mrad',ex,ey,eoff),
    P('TD_V')==1 and math.abs(P('TD_X')-ex)<0.3 and math.abs(P('TD_Y')-ey)<0.3 and P('LOC_V')==0)
check('A: TD range 34.x NM (slant), not friendly',P('TD_R')>33.8 and P('TD_R')<34.6 and P('TD_F')==0)
local list=slots()
local x2,y2=expect(obj_pos(302))
local s302=near(list,x2,y2,0.3)
check('A: 302 (TWS) hostile triangle, solid, range 35, alt 27',s302 and s302.s==1 and s302.d==0 and s302.r==35 and s302.a==27)
local x4,y4=expect(obj_pos(304))
local s304=near(list,x4,y4,0.3)
check('A: 304 (datalink only) hostile triangle, dotted, 70 NM, 33 kft',s304 and s304.s==1 and s304.d==1 and s304.r==70 and s304.a==33)
check('A: exactly these two contacts inside 15 deg (301 is the TD box)',#list==2)
check('A: data blocks on (looking 28 deg off the nose)',P('BLK')==1 and P('WORLD')==1 and P('ON')==1)
check('A: aircraft heading 064 mag, LOS heading 036 mag',P('HDG')==64 and P('LOS')==36)
check('A: IAS 300, AOA 14.2 (4.2 deg in cockpit units, as the HUD), ALT 25 + 000 (F-15E split), M 0.87, G 1.3 (max 1.3), A4C (AIM-120C x4), ASE circle solid with the lock, no cross',
    P('IAS')==300 and math.abs(P('AOA')-14.2)<1e-9 and P('ALTLOW')==0 and P('ALTK')==25 and P('ALTH')==0 and P('MACH')==0.87
    and P('G')==1.3 and P('GMAX')==1.3 and P('WSEL')==3 and P('WCNT')==4 and P('WVAR')==2 and P('ASE')==2 and P('CROSS')==0)
check('A: target range and closure block (34.x NM, 933 kt)',P('TGT')==1 and P('TRNG')>33 and P('VC')==933)
check('A: radar mode TWS',P('MODE')==2)
save('A')
local function logged(text) for _,l in ipairs(S.logs) do if l:find(text,1,true) then return true end end return false end
if IO_MODE~='normal' then
    if IO_MODE=='dcs' then
        check('dcs: handles without seek/setvbuf seen and logged',logged('file handle methods: write yes, flush yes, setvbuf no, seek no'))
        check('dcs: record stream through flush, device follows it',logged('writing a record stream through one handle kept open')
            and logged('first view pose record received (export writer mode 3)') and not logged('given up') and not logged('missed'))
    elseif IO_MODE=='vbuf' then
        check('vbuf: no flush, stream through setvbuf',logged('flush no, setvbuf yes') and logged('writing a record stream through one handle kept open')
            and not logged('record stream not usable'))
    elseif IO_MODE=='nobuf' then
        check('nobuf: export logged why and writes by reopening',logged('record stream not usable (file handles have neither flush nor setvbuf)')
            and logged('writing each record by reopening the file'))
        check('nobuf: device reads by reopening (writer mode 2), never follows',logged('first view pose record received (export writer mode 2)') and not logged('missed'))
    elseif IO_MODE=='lostflush' then
        check('lostflush: read-back check failed, export reopens',logged('record not readable back through another handle') and logged('writing each record by reopening the file'))
    else
        check('sticky: export streams, device missed records 3 times and reads by reopening',logged('writing a record stream through one handle kept open')
            and logged('missed records (3)') and logged('following the record stream given up (records missed 3 times)'))
    end
    check('first pose record logged',logged('first view pose record received'))
    -- after any fallback the display keeps up frame by frame
    local worst=0
    for i=1,60 do
        W.head_yaw=(-28+i*0.2)*RAD;frames(1)
        local x,y=expect(obj_pos(301))
        if P('TD_V')~=1 then worst=99 else worst=math.max(worst,math.abs(P('TD_X')-x),math.abs(P('TD_Y')-y)) end
    end
    check(string.format('%s: TD box follows a turning head every frame (max %.3f mrad)',IO_MODE,worst),worst<0.3)
    for _,l in ipairs(S.logs) do if l:find('HMD') then print('LOG',l) end end
    print(fail==0 and ('PASS all HMD checks ('..IO_MODE..')') or ('FAILURES '..fail))
    os.exit(fail==0 and 0 or 1)
end
-- normal: the record stream is followed through kept-open handles; files are
-- opened only at a rotation (every 32 records, both sides) and for the
-- export's read-back check every 2 s - instead of twice per frame.
check('normal: stream written and followed, nothing missed',logged('writing a record stream through one handle kept open')
    and logged('first view pose record received (export writer mode 3)') and not logged('given up') and not logged('missed'))
do
    local o0=pose_opens
    frames(320)
    local n=pose_opens-o0
    check(string.format('normal: %d pose-file opens in 320 frames (reopening: 640)',n),n<=30)
end
-- Pause: the export goes on writing (300 frames) while the cockpit does not update.
do
    for _=1,300 do SIM.t=SIM.t+FRAME;LuaExportAfterNextFrame() end
    frames(40)
    local x,y=expect(obj_pos(301))
    check('after a pause (300 records unread): no miss counted, TD box on target',not logged('missed') and P('TD_V')==1
        and math.abs(P('TD_X')-x)<0.3 and math.abs(P('TD_Y')-y)<0.3)
end
-- Export idle for 0.6 s: the read handle is let go, and taken again when records return.
do
    key('diag')
    for _=1,60 do update() end
    local released=P('D_READ')==2
    frames(30)
    check('export idle: read handle released (READ 2), following again when records return (READ 1)',released and P('D_READ')==1
        and not logged('missed'))
    key('diag')
end
-- range and declutter
key('range');key('range') -- 80 -> 10 -> 20
frames(2)
check('range 20 NM: 304 (70 NM) gone; 302 kept (TWS track: any range) and the TD box',#slots()==1 and slots()[1].s==1 and slots()[1].d==0
    and P('TD_V')==1 and P('NOTE')==1 and P('NOTEV')==20)
key('range');key('range') -- 40, 80
frames(2)
check('range back to 80 NM',#slots()==2)
key('dclt');frames(2)
check('declutter 1: datalink-only 304 hidden, 302 kept',#slots()==1 and slots()[1].d==0 and P('NOTE')==2 and P('NOTEV')==1)
key('dclt');frames(2)
check('declutter 2: no contacts, TD box kept',#slots()==0 and P('TD_V')==1)
key('dclt');frames(2)
check('declutter 0 again',#slots()==2)
frames(250)
check('note cleared after about 2 s',P('NOTE')==0)

-- 4. View B: 27 deg right: friendlies, locator toward 301 ----------------------
W.head_yaw,W.head_pitch=27*RAD,0
frames(15)
list=slots()
local fx2,fy2=expect(obj_pos(202));local fx3,fy3=expect(obj_pos(203))
local f2,f3=near(list,fx2,fy2,0.3),near(list,fx3,fy3,0.3)
check('B: friendlies 202/203 as circles, dotted (datalink only)',f2 and f3 and f2.s==2 and f3.s==2 and f2.d==1)
local _,_,off=expect(obj_pos(301))
check(string.format('B: locator on, angle %d (expected %.0f), TD off',P('LOC_DEG') or -1,off),P('LOC_V')==1 and P('TD_V')==0 and math.abs(P('LOC_DEG')-off)<=1)
check('B: locator points left (rotation ~ +90 deg)',math.abs(P('LOC_ROT')-math.pi/2)<0.15)
save('B')

-- 5. View C: back left at the flight -------------------------------------------------
W.head_yaw,W.head_pitch=-120*RAD,-1*RAD
frames(15)
list=slots()
local cx2,cy2=expect(obj_pos(102));local cx3,cy3=expect(obj_pos(103))
local m2,m3=near(list,cx2,cy2,0.5),near(list,cx3,cy3,0.5)
check('C: flight members 3 and 4 (circle + number)',m2 and m3 and m2.s==4 and m3.s==4 and m2.n==3 and m3.n==4)
save('C')

-- 5b. Looking down at the PACS (SIT page): the whole HMD blanks -------------------
W.head_yaw,W.head_pitch=-20*RAD,-35*RAD
frames(12)
check('looking down at the left MPCD: whole page blanked (CK 1)',P('CK')==1 and P('ON')==1)
W.head_yaw,W.head_pitch=-90*RAD,-30*RAD
frames(12)
check('looking 90 deg left, 30 deg down (over the canopy rail): not blanked',P('CK')==0)
W.head_yaw,W.head_pitch=0,-12*RAD
frames(12)
check('12 deg down ahead (lower HUD): not blanked',P('CK')==0)
W.head_yaw,W.head_pitch=0,-16*RAD
frames(12)
check('16 deg down ahead (instrument panel): blanked',P('CK')==1)

-- 6. View D: heading 045, straight ahead, through the HUD ------------------------
W.heading=45*RAD;W.head_yaw,W.head_pitch=0,0
frames(15)
check('D: looking through the HUD: data blocks blank',P('BLK')==0)
check('D: 301 inside the HUD: TD box left to the HUD',P('TD_V')==0 and P('LOC_V')==0)
key('diag');frames(15)
local dx,dy=expect(obj_pos(301))
check('D + DIAG: TD box shown in the HUD for alignment checks, on target',P('TD_V')==1 and math.abs(P('TD_X')-dx)<0.3 and math.abs(P('TD_Y')-dy)<0.3)
check('D + DIAG: nose-line diamond at the centre (head straight ahead)',P('BS_V')==1 and math.abs(P('BS_X'))<0.2 and math.abs(P('BS_Y'))<0.2)
check('D + DIAG: pose 1, head 0/0, rows and source shown',P('D_POSE')==1 and P('D_HY')==0 and P('D_HP')==0 and P('D_ROWS')>10 and P('D_SRC')==1)
check('D + DIAG: pose read by following the stream (READ 1, writer 3, no misses)',P('D_READ')==1 and P('D_WM')==3 and P('D_MISS')==0)
save('D')
W.head_yaw=-20*RAD;frames(12)
check('DIAG head yaw -20 from the pose',math.abs(P('D_HY')+20)<0.15)
for _=1,5 do SetCommand(2142,20);SetCommand(2143,3) end
frames(12,function() SetCommand(2142,20);SetCommand(2143,3) end)
check('DIAG simulator head angles (2142 = 20 left -> -20)',P('D_SVC')==1 and P('D_SY')==-20 and P('D_SP')==3)
key('diag');frames(2)
check('DIAG off: nose-line diamond hidden',P('DIAG')==0 and P('BS_V')==0)

-- 7. Bank sign check ---------------------------------------------------------------
W.heading=70*RAD;W.bank=40*RAD;W.bank_report=1;W.head_yaw=20*RAD
key('diag')
frames(200)
check('bank reported as a right roll: sign stays +1, head yaw +20 relative to the aircraft',P('D_SIGN')==1 and math.abs(P('D_HY')-20)<0.2)
W.bank_report=-1
frames(60)
local wrong=P('D_HY')
frames(400)
check(string.format('bank reported with the other sign: export switches to -1 (yaw %.1f before, %.1f after)',wrong,P('D_HY')),
    P('D_SIGN')==-1 and math.abs(P('D_HY')-20)<0.2 and math.abs(wrong-20)>1)
check('sign change logged',logged('Bank sign set to -1'))
W.bank_report=1;W.bank=0;W.head_yaw=0
frames(400)
check('level flight is no evidence: the sign stays -1',P('D_SIGN')==-1)
W.bank=-35*RAD;frames(500)
check('... and back to +1 after banked flight with the original sign',P('D_SIGN')==1)
W.bank=0;key('diag')

-- 8. Outside the cockpit -----------------------------------------------------------
W.cam_far=true;frames(5)
check('external view: no world symbols, data blocks stay',P('WORLD')==0 and P('TD_V')==0 and #slots()==0 and P('BLK')==1)
W.cam_far=false;frames(5)
check('back in the cockpit: world symbols return',P('WORLD')==1)
key('onoff');frames(3)
check('HMD off: page off, nothing world-fixed',P('ON')==0 and P('WORLD')==0 and P('BLK')==0 and #slots()==0)
key('onoff');frames(3)
check('HMD on again',P('ON')==1 and P('WORLD')==1)

-- 9. Moving: ownship 250 m/s, targets 240 m/s, a close crosser at 300 m/s ------------
W.moving=true;W.head_yaw,W.head_pitch=-28*RAD,0;W.t309=SIM.t
-- A close crossing bandit, world picture only (datalink, dotted).
SIM.objects[309]={Name='MiG-29S',CoalitionID=1,GroupName='Bandit-X',UnitName='Bandit-X-1',
    Type={level1=1,level2=1,level3=1,level4=50},Position={x=0,y=0,z=0},Heading=160*RAD}
local t0=SIM.t
for id,p in pairs(base_pos) do base_pos[id]=add(p,obj_vel(id),-t0) end
-- (base positions shifted so that every object is where it was at t0)
local own0=W.own0;W.own0=add(own0,v3(250*math.cos(W.heading),0,250*math.sin(W.heading)),-t0)
local max_td,max_x,max_309,n309=0,0,0,0
local raw_err=0
frames(100) -- the next world scan (1 s) finds the new bandit
for _=1,200 do
    frames(1)
    local x,y=expect(obj_pos(301))
    if P('TD_V')==1 then max_td=math.max(max_td,math.abs(P('TD_X')-x),math.abs(P('TD_Y')-y)) end
    local x9,y9,off9=expect(obj_pos(309))
    if off9<14 then
        local s=near(slots(),x9,y9,3)
        if s then n309=n309+1;max_309=math.max(max_309,math.abs(s.x-x9),math.abs(s.y-y9)) end
    end
end
check(string.format('moving: TD box within 0.3 mrad of the true target every frame (max %.3f)',max_td),max_td<0.3)
check(string.format('moving: close crosser (world, velocity from samples) tracked within 1.5 mrad (max %.2f, %d frames)',max_309,n309),n309>50 and max_309<1.5)
save('moving')

-- 10. Back to rest --------------------------------------------------------------------
SIM.objects[309]=nil
W.moving=false;W.own0=own0;for id in pairs(base_pos) do base_pos[id]={x=SIM.objects[id].Position.x,y=SIM.objects[id].Position.y,z=SIM.objects[id].Position.z} end
W.station=1;W.head_yaw,W.head_pitch=-12*RAD,2*RAD
frames(70) -- payload is read every 0.5 s
check('AIM-9 selected: no seeker parameter is written (the AIM-9 cue is gone)',P('WSEL')==1 and PARAMS.WS_IR_MISSILE_SEEKER_DESIRED_AZIMUTH==nil)

-- 10b. Missile range bar (launch zone) -------------------------------------------------
do
    local function dist301() local o,p=own_pos(),obj_pos(301);return math.sqrt((p.x-o.x)^2+(p.y-o.y)^2+(p.z-o.z)^2) end
    local DH=110
    local function y(r,S) return math.floor(math.max(0,math.min(1,r/(S*1852)))*DH*10+0.5)/10 end
    W.station=3;W.dlz={RAERO=74000,RPI=61000,RTR=27000,RMIN=900};W.shoot=true
    frames(70)
    local r=dist301()
    local function marks() return P('DLZ_VMIN'),P('DLZ_VPI'),P('DLZ_VMAX') end
    -- As the HUD: the scale's top is the radar's range setting (40 NM here).
    check(string.format('range bar: AIM-120, 301 locked with a launch zone: shown, scale 40 NM = the radar range, as the HUD (target %.1f NM)',r/1852),
        P('BLK')==1 and P('DLZ_V')==1 and P('DLZ_S')==40 and P('DLZ_MID')==20)
    check(string.format('range bar: RMIN %.1f / RTR %.1f / RPI %.1f / RAERO %.1f mrad up the 110 mrad scale (before size), all three ticks on the scale',P('DLZ_YMIN'),P('DLZ_YTR'),P('DLZ_YPI'),P('DLZ_YMAX')),
        P('DLZ_YMIN')==y(900,40) and P('DLZ_YTR')==y(27000,40) and P('DLZ_YPI')==y(61000,40) and P('DLZ_YMAX')==y(74000,40) and P('DLZ_X0')==0
        and select(1,marks())==1 and select(2,marks())==1 and select(3,marks())==1)
    check(string.format('range bar: target caret at %.1f mrad (%.1f NM)',P('DLZ_YTGT'),r/1852),math.abs(P('DLZ_YTGT')-y(r,40))<=0.15)
    check('range bar: SHOOT while the sight authorises a launch',P('DLZ_SHOOT')==1)
    check('range bar scale source logged',logged("range bar scale: 40 NM (the radar's range setting, as the HUD)"))
    save('DLZ')
    W.shoot=false;frames(30)
    check('range bar: no SHOOT without launch authorisation',P('DLZ_SHOOT')==0 and P('DLZ_V')==1)
    -- Radar on 20 NM: RPI 32.9 and RAERO 40 NM are off the scale, not drawn;
    -- RMIN and the no-escape bar stay; the target (34 NM) sits at the top.
    W.radar_nm=20;frames(30)
    local vmin,vpi,vmax=marks()
    check(string.format('radar 20 NM: scale 20, RPI and RAERO beyond it hidden (%d %d %d), RTR %.1f mrad, target pinned at the top',vmin,vpi,vmax,P('DLZ_YTR')),
        P('DLZ_S')==20 and vmin==1 and vpi==0 and vmax==0 and P('DLZ_YTR')==y(27000,20) and P('DLZ_YTGT')==DH)
    W.radar_nm=80;frames(30)
    check('radar 80 NM: scale 80, all ticks back',P('DLZ_S')==80 and P('DLZ_VPI')==1 and P('DLZ_VMAX')==1 and P('DLZ_YMAX')==y(74000,80))
    -- AIM-9 selected: the HUD's fixed 10 NM scale.
    W.radar_nm=nil;W.station=1;W.dlz={RAERO=14000,RPI=11000,RTR=5000,RMIN=600};frames(70)
    check(string.format('AIM-9 selected: scale 10 NM as the HUD (%g), RAERO %.1f mrad',P('DLZ_S'),P('DLZ_YMAX')),P('WSEL')==1 and P('DLZ_S')==10 and P('DLZ_YMAX')==y(14000,10) and P('DLZ_VMAX')==1)
    W.station=3
    -- No radar range in the sight data: automatic scale, 1.15 x RAERO; it
    -- steps up at once and down only with 5 % to spare.
    W.radar_nm=false
    W.dlz={RAERO=16300,RPI=15000,RTR=6000,RMIN=900};frames(70) -- 1.15 x 8.8 NM = 10.1 NM
    local up=P('DLZ_S')
    W.dlz={RAERO=16000,RPI=15000,RTR=6000,RMIN=900};frames(30) -- 9.94 NM: still above 9.5
    local held=P('DLZ_S')
    W.dlz={RAERO=15200,RPI=14000,RTR=6000,RMIN=900};frames(30) -- 9.44 NM
    check(string.format('no radar range: automatic scale 20 -> holds 20 at 9.9 NM -> 10 at 9.4 NM (%g, %g, %g)',up,held,P('DLZ_S')),up==20 and held==20 and P('DLZ_S')==10)
    check('range bar: target beyond the scale pinned at the top',P('DLZ_YTGT')==DH)
    check('automatic scale logged',logged('range bar scale: 10 NM (automatic, 1.15 x RAERO)') or logged('range bar scale: 20 NM (automatic, 1.15 x RAERO)'))
    W.radar_nm=nil
    W.dlz=nil;frames(30)
    check('range bar: no launch zone in the record -> hidden',P('DLZ_V')==0 and P('TGT')==1)
    check('range bar: hidden reason logged (no launch zone)',logged('range bar: hidden: no launch zone'))
    W.dlz={RAERO=74000,RPI=61000,RTR=27000,RMIN=900};W.station=0;frames(70)
    check('range bar: the launch zone decides, not the selected station (CurrentStation 0: shown)',P('WSEL')==0 and P('DLZ_V')==1)
    W.station=3;W.locks='none';frames(70)
    check('range bar: nothing locked -> hidden, reason logged',P('TGT')==0 and P('DLZ_V')==0 and logged('range bar: hidden: no locked target'))
    -- FC3 TWS: three designated targets, all with flags 0x20 only and a
    -- launch zone each; the first is the primary.
    W.locks='fc3';frames(70)
    local d301=record(301,32).distance
    check(string.format('FC3 TWS, 3 designated targets (same flags 0x08): primary = the first (301, %.1f NM), its zone on the bar',P('TRNG')),
        P('TGT')==1 and math.abs(P('TRNG')-d301/1852)<0.06 and P('DLZ_V')==1 and P('DLZ_YMAX')==y(74000,40))
    check('FC3 TWS: lock list and the choice logged',logged('locks: TWS, 3 records, primary #1 (first): #1 id 301 flags 8 zone 40.0/32.9 NM'))
    W.locks='tws';frames(70)
    key('diag');frames(30)
    check('DIAG: raw launch zone in NM (40.0 32.9 14.6 0.5), scale 40 from the radar (source 1)',P('D_DZA')==40 and P('D_DZP')==32.9 and P('D_DZT')==14.6 and P('D_DZM')==0.5
        and P('D_DZS')==40 and P('D_DZW')==1)
    check('range bar raw numbers logged with own altitude and Mach',logged('range bar data: own 25000 ft Mach 0.87; target'))
    key('diag');frames(2)
    W.head_yaw,W.head_pitch=0,0;W.heading=45*RAD;frames(15)
    check('range bar inside the data blocks: blanked while looking through the HUD',P('BLK')==0)
    W.head_yaw,W.head_pitch=-12*RAD,2*RAD;W.heading=70*RAD;frames(15)
    -- Export stopped: after 1 s no target block and no range bar.
    for _=1,120 do update() end
    check('status older than 1 s: target block and range bar hidden',P('TGT')==0 and P('DLZ_V')==0)
    frames(30)
    check('status back: range bar back',P('DLZ_V')==1)
    W.dlz=nil;W.shoot=false
end

-- 10c. TWS volley: the HUD target steps at each launch; times to impact ------------
do
    W.locks='fc3';W.dlz={RAERO=74000,RPI=61000,RTR=27000,RMIN=900};W.shoot=true;W.station=3
    W.head_yaw,W.head_pitch=-28*RAD,1*RAD;W.heading=70*RAD
    frames(40)
    check(string.format('volley: before launch the time line shows the time of flight (%.0f SEC, steady), ASE circle solid',P('TOF')),
        P('TOFM')==1 and P('TOF')>20 and P('TOF')<120 and P('ASE')==2)
    local d=function(id) local o,p=own_pos(),obj_pos(id);return math.sqrt((p.x-o.x)^2+(p.z-o.z)^2)/1852 end
    -- FC3 moves CurrentStation on to the next loaded AIM-120 station (3, 4, 8, 9).
    W.fired=1;W.station=4;frames(40)
    check(string.format('volley: launch 1 at 301 -> TD box / range scale on 302 (TRNG %.1f, 302 at %.1f NM)',P('TRNG'),d(302)),math.abs(P('TRNG')-d(302))<0.1)
    W.fired=2;W.station=8;frames(40)
    check(string.format('volley: launch 2 at 302 -> on 303 (TRNG %.1f, 303 at %.1f NM), beyond its RAERO 25 NM: no time of flight',P('TRNG'),d(303)),math.abs(P('TRNG')-d(303))<0.1 and P('TOFM')==0)
    W.fired=3;W.station=9;frames(40)
    check(string.format('volley: launch 3 at 303 -> back on 301 (TRNG %.1f), time to impact %.0f SEC flashing, time to active T %.0f',P('TRNG'),P('TOF'),P('TTA')),
        math.abs(P('TRNG')-d(301))<0.1 and P('TOFM')==2 and P('TOF')>0 and P('TTA')>0 and P('TTA')<P('TOF'))
    check(string.format('volley: the TD box (301) carries its time to impact below (%.0f s) and the shoot cue',P('TD_T')),P('TD_V')==1 and math.abs(P('TD_T')-P('TOF'))<=1 and P('TD_TA')==0 and P('TD_SH')==1)
    local labels=0
    for _,sl in ipairs(slots()) do if sl.r==35 and (P('C'..sl.i..'_T') or -1)>=0 then labels=labels+1 end end
    check('volley: 302 in view carries its own time to impact',labels==1)
    local rows=S.read(logs..'F15DL_data_v2.txt') or ''
    check('volley: 303 (fired beyond its RAERO) in flight without a time: -2 in its row ("--")',rows:find('\n303 [^\n]* %-2%.0 0\n')~=nil)
    check('volley: weapon line A1C (one AIM-120C left), ASE circle solid',P('WSEL')==3 and P('WCNT')==1 and P('WVAR')==2 and P('ASE')==2 and P('CROSS')==0)
    local f0=P('FLASH');frames(25);local f1=P('FLASH')
    check('volley: the time line flashes after launch (FLASH toggles)',f0~=f1)
    if P('FLASH')~=1 then frames(25) end
    save('TOT')
    W.fired=0;W.station=3;W.locks='tws';W.shoot=false;W.dlz=nil
end

-- 11. Coverage and cost -----------------------------------------------------------------
local norm={}
for name in pairs(written) do norm[(name:gsub('^F15HMD_C%d+_','F15HMD_C#_'))]=true end
local missing={}
for name in io.lines('/tmp/hmd_page_params.txt') do
    local n=name:gsub('^F15HMD_C%d+_','F15HMD_C#_')
    if not norm[n] then missing[#missing+1]=name end
end
check('every parameter of the helmet page was written by the device'..(#missing>0 and (' (missing '..table.concat(missing,' ')..')') or ''),#missing==0)
local foreign={}
for name in pairs(written) do
    if not name:match('^F15HMD_') then foreign[#foreign+1]=name end
end
check('the device writes no other parameters'..(#foreign>0 and (' ('..table.concat(foreign,' ')..')') or ''),#foreign==0)
-- cost: 48 rows, a new pose every update
W.head_yaw=-28*RAD
local c0=os.clock();local n=0
for _=1,500 do SIM.t=SIM.t+FRAME;LuaExportAfterNextFrame();n=n+1 end
local export_ms=(os.clock()-c0)*1000/n
c0=os.clock()
for _=1,500 do SIM.t=SIM.t+FRAME;LuaExportAfterNextFrame();update() end
local both_ms=(os.clock()-c0)*1000/500
print(string.format('COST export %.3f ms/frame (incl. 10 Hz data file), export+HMD device %.3f ms/frame -> HMD device %.3f ms/frame',export_ms,both_ms,both_ms-export_ms))
check('HMD device under 0.25 ms per update with 48 rows (Lua 5.1 here)',both_ms-export_ms<0.25)
for _,l in ipairs(S.logs) do if l:find('HMD') then print('LOG',l) end end
print(fail==0 and 'PASS all HMD checks' or ('FAILURES '..fail))
os.exit(fail==0 and 0 or 1)
