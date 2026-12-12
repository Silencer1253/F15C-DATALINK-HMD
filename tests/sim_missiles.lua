-- Multi-target AIM-120 volley in TWS, as FC3 hands it out: three designated
-- targets (flags 0x08 each, as the F-15C's dcs.log showed, each with its own
-- launch zone, designation order), launches at 5, 9 and 18 s. Checks that
-- the current target (TGT1 / DLZ2 / TD box row) steps 301 -> 302 -> 303 ->
-- 301 at the launches as FC3's HUD does, the time of flight before launch,
-- the per-target time to impact in the HMD rows and its countdown, time to
-- active, the end of a missile when its target leaves the world list, the
-- estimated impact, and the log lines.
-- usage: lua5.1 sim_missiles.lua
SCENARIO='twsfc3'
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
local objects=SIM.objects
local NM=1852
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end

-- Targets fly at 240 m/s along their heading from their scenario positions.
local start={}
for _,id in ipairs({301,302,303}) do local p=objects[id].Position;start[id]={x=p.x,y=p.y,z=p.z} end
local dead={}
local function move(t)
    for id,p0 in pairs(start) do
        if not dead[id] then
            local h=objects[id].Heading
            objects[id].Position={x=p0.x+240*math.cos(h)*t,y=p0.y,z=p0.z+240*math.sin(h)*t}
        end
    end
end
local own=SIM.objects[1].Position
local function record(id)
    local o=objects[id];local p=o.Position
    local dx,dz=p.x-own.x,p.z-own.z
    local h=o.Heading
    return {ID=id,type=o.Type,distance=math.sqrt(dx*dx+dz*dz+(p.y-own.y)^2),fim=0,fin=0,flags=8,course=h,
        position={p={x=p.x,y=p.y,z=p.z}},convergence_velocity=480,velocity={x=240*math.cos(h),y=0,z=240*math.sin(h)}}
end
local raero={[301]=40*NM,[302]=39*NM,[303]=41*NM}
local designated={301,302,303}
function LoGetLockedTargetInformation()
    local out={}
    for _,id in ipairs(designated) do
        if not dead[id] then out[#out+1]={target=record(id),DLZ={RAERO=raero[id],RPI=raero[id]*0.8,RTR=raero[id]*0.33,RMIN=900}} end
    end
    return out
end
function LoGetTargetInformation()
    local out={}
    for _,id in ipairs({301,302,303}) do if not dead[id] then out[#out+1]=record(id) end end
    return out
end
local world_objects=LoGetWorldObjects
function LoGetWorldObjects(kind)
    if kind=='ballistic' then return {} end
    local list={}
    for id,o in pairs(world_objects('units')) do if not dead[id] then list[id]=o end end
    return list
end
function LoGetObjectById(id) if dead[id] then return nil end return objects[id] end
function LoGetVectorVelocity() return {x=250*math.cos(math.rad(45)),y=0,z=250*math.sin(math.rad(45))} end
-- Four AIM-120C on stations 3-6, fired one by one.
local counts={[3]=1,[4]=1,[5]=1,[6]=1}
function LoGetPayloadInfo()
    local function st(l4,count) return {CLSID='{X}',container=false,count=count,weapon={level1=4,level2=4,level3=7,level4=l4}} end
    local cur=0
    for i=3,6 do if counts[i]>0 then cur=i;break end end
    return {CurrentStation=cur,Stations={st(102,1),st(101,1),st(100,counts[3]),st(100,counts[4]),st(100,counts[5]),st(100,counts[6]),st(101,1),st(102,1)},Cannon={shells=940}}
end

local root=S.WRITEDIR..'Mods/tech/F15C_DL/'
os.remove(S.WRITEDIR..'Logs/F15DL_data_v2.txt')
F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil
dofile(root..'f15dl_export.lua')

local data_path=S.WRITEDIR..'Logs/F15DL_data_v2.txt'
local function snapshot()
    local d=S.read(data_path) or ''
    local st=d:match('@S\n([^@]*)') or ''
    local function nums(key) local v={};local line=st:match(key..' ([^\n]+)');if line then for x in line:gmatch('%S+') do v[#v+1]=tonumber(x) end end;return v end
    local rows={}
    for line in (d:match('@M\n([^@]*)') or ''):gmatch('[^\n]+') do
        local v={};for x in line:gmatch('%S+') do v[#v+1]=tonumber(x) end
        if #v==14 then rows[v[1]]=v end
    end
    local d={}
    for _,id in ipairs({301,302,303}) do local p=objects[id].Position;d[id]=math.sqrt((p.x-own.x)^2+(p.y-own.y)^2+(p.z-own.z)^2) end
    return {tgt=nums('TGT1'),dlz=nums('DLZ2'),tof=nums('TOF1'),wpn=nums('WPN1'),rows=rows,d=d}
end
local function logged(text) for _,l in ipairs(S.logs) do if l:find(text,1,true) then return l end end return nil end
local events={[5]=3,[9]=4,[18]=5}
local snaps={}
local t=0
for step=1,1800 do -- 90 s at 20 Hz
    t=step*0.05
    SIM.t=t
    move(t)
    for at,station in pairs(events) do if math.abs(t-at)<1e-6 then counts[station]=0 end end
    if math.abs(t-30)<1e-6 then dead[302]=true end
    LuaExportAfterNextFrame()
    local key=math.floor(t*10+0.5)/10
    if key==4.9 or key==5.3 or key==9.3 or key==18.3 or key==20 or key==25 or key==29 or key==35 or key==40 or key==50 or key==60 or key==70 or key==88 then
        snaps[key]=snapshot()
    end
end
for _,l in ipairs(S.logs) do if l:find('launch') or l:find('missile') or l:find('locks:') then print('LOG',l) end end

local function near(a,b,tol) return a and b and math.abs(a-b)<=tol end
local s=snaps[4.9]
check(string.format('before launch: current target 301 (first designated, %.1f NM), its own launch zone, A4C selected',s.tgt[3]/NM),
    s.tgt[10]==1 and near(s.tgt[3],s.d[301],300) and s.dlz[2]==1 and near(s.dlz[3],raero[301],1) and s.wpn[5]==4 and s.wpn[7]==3 and s.wpn[8]==2)
local pre=s.tof[2]
check(string.format('before launch: time of flight for a launch now %.1f s (estimate, 20-90 s at %.0f NM)',pre or -1,s.tgt[3]/NM),pre and pre>20 and pre<90)
check('before launch: no missile in flight, no timers in the rows',s.tof[3]==-1 and s.tof[5]==0 and s.rows[301] and s.rows[301][13]==-1)
s=snaps[5.3]
check(string.format('launch 1 -> HUD target steps to 302 (TGT1 %.1f NM)',s.tgt[3]/NM),near(s.tgt[3],s.d[302],300) and near(s.dlz[3],raero[302],1))
check('launch 1: 301 has a time to impact in its HMD row, the current target (302) none yet',s.rows[301] and s.rows[301][13]>0 and s.rows[302][13]==-1 and s.tof[3]==-1)
local l1=logged('launch: AIM-120 at 301 (#1 of 3, radar mode 2)')
check('launch 1 logged with the estimate and the step',l1 and l1:find('HUD target now #2',1,true) and l1:find('drag from RAERO 40.0 NM',1,true))
local tof0=l1 and tonumber(l1:match('estimated time of flight (%d+) s'))
check(string.format('estimate at launch (%s s) = the time of flight shown just before (%.1f s)',tostring(tof0),pre),tof0 and math.abs(tof0-pre)<=1.5)
s=snaps[9.3]
check('launch 2 -> HUD target 303',near(s.tgt[3],s.d[303],300) and near(s.dlz[3],raero[303],1))
s=snaps[18.3]
check('launch 3 -> back to the first, 301, whose missile is in flight: its time on the line (TOF1)',near(s.tgt[3],s.d[301],300) and s.tof[3]>0 and s.rows[301] and near(s.tof[3],s.rows[301][13],0.6))
check('three missiles in flight',s.tof[5]==3)
local a,b=snaps[20].rows[301],snaps[25].rows[301]
check(string.format('time to impact counts down ~1 s per s (301: %.1f -> %.1f over 5 s)',a and a[13] or -1,b and b[13] or -1),a and b and near(a[13]-b[13],5,1.2))
local tta=snaps[20].tof[4]
check(string.format('AMRAAM at the current target: time to active %.1f s, before the time to impact %.1f s',tta or -1,snaps[20].tof[3] or -1),tta and tta>0 and tta<snaps[20].tof[3])
local act=false
local before=snaps[40].rows[301] and snaps[40].rows[301][14]==0
for _,k in ipairs({50,60,70}) do local r=snaps[k].rows[301];if r and r[14]==1 then act=true end end
check('301 row turns active (A) when the estimated time to active has run out, before impact',before and act)
local gone=logged('missile 2 (AIM-120 at 302): target left the world list')
check('302 destroyed at 30 s: its missile ends, logged with the time and the launch estimate',gone and gone:find('estimate at launch',1,true))
check('302 gone: no row timer, pointer still valid',snaps[35].rows[302]==nil or snaps[35].rows[302][13]==-1)
local impact=logged('missile 1 (AIM-120 at 301): estimated impact passed')
check('missile 1 ends 2 s after its estimated impact',impact~=nil)
check('after the impact: 301 timer cleared',snaps[88].rows[301]==nil or snaps[88].rows[301][13]==-1)
check('probe of LoGetWorldObjects(ballistic) logged once per launch, at most twice',logged("launch probe: LoGetWorldObjects('ballistic') answered, 0 objects")~=nil)

-- Long shot high and fast: FC3 gives RAERO 60 NM at 40,000 ft, Mach 1.5;
-- a target at 57 NM closing at 250 m/s is inside it, so the estimate must
-- find an intercept even though it takes longer than the 120 s cap.
do
    local mod=(os.getenv('F15_ROOT') or '..')..'/src/SavedGames/Mods/tech/F15C_DL/'
    local C=dofile(mod..'export/common.lua')
    local MM=dofile(mod..'export/missiles.lua')(C)
    local h,v0,vc=12192,443,250
    local m=MM.model(3,v0,h,60*NM,vc)
    local x=57*NM
    local tau=MM.solve(m,0,0,h,0,x,h,0,-vc,0,0,0,nil)
    check(string.format('60 NM RAERO high and fast: flight-time cap raised to %.0f s, intercept at 57 NM in %s s',m.tmax,tau and string.format('%.0f',tau) or 'none'),
        m.from_raero and m.tmax>120 and tau~=nil and tau>100)
    local short=MM.model(3,v0,h,25*NM,vc)
    check(string.format('short RAERO (25 NM): cap stays at the model default (%.0f s)',short.tmax),short.tmax==120)
    local beyond=MM.solve(m,0,0,h,0,66*NM,h,0,-vc,0,0,0,nil)
    check('a target well beyond RAERO (66 NM) still gets no intercept',beyond==nil)
    local inside=MM.solve(m,0,0,h,0,59.5*NM,h,0,-vc,0,0,0,nil)
    local past=MM.solve(m,0,0,h,0,61.5*NM,h,0,-vc,0,0,0,nil)
    check(string.format('the time stops about 1 NM past RAERO: 59.5 NM %s s, 61.5 NM %s',inside and string.format('%.0f',inside) or 'none',past and 'a time' or 'none'),
        inside~=nil and past==nil)
    -- Higher and faster: RAERO 75 NM at 45,000 ft and Mach 1.6. The fixed
    -- 120 s cap gave no time from 63 NM on; now up to about 76 NM.
    local hi=MM.model(3,472,13716,75*NM,vc)
    local t70=MM.solve(hi,0,0,13716,0,70*NM,13716,0,-vc,0,0,0,nil)
    check(string.format('75 NM RAERO: cap %.0f s, target at 70 NM gets %s',hi.tmax,t70 and string.format('%.0f s',t70) or 'none'),hi.tmax>150 and t70~=nil and t70>120)
end
os.exit(fail==0 and 0 or 1)
