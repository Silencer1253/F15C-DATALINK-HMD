-- Scripted F-15C scenario with stubbed DCS export API.
-- SCENARIO: tws | twsfc3 | twszone | stt | sensor | denied | mig
local S=dofile((os.getenv('F15_ROOT') or '..')..'/tests/stub_common.lua')
local scenario=SCENARIO or arg[1] or 'tws'
local NM,FT=1852,0.3048
local own_heading=math.rad(45)
local DECL=math.rad(6) -- 6 deg east declination: magnetic = true - 6
-- F15_OWN_XZ="x,z" moves the whole picture (renders over the chart tiles at hand).
local own={x=0,y=25000*FT,z=0}
do local x,z=(os.getenv('F15_OWN_XZ') or ''):match('^(%-?[%d%.]+),(%-?[%d%.]+)$');if x then own.x,own.z=tonumber(x),tonumber(z) end end
-- x north, z east. bearing/heading in degrees true.
local function place(brg,nm,ft)
    local b=math.rad(brg)
    return {x=own.x+nm*NM*math.cos(b),y=(ft or 0)*FT,z=own.z+nm*NM*math.sin(b)}
end
local units={
    -- id, name, coalition, group, bearing, nm, ft, heading, type level4
    {101,'F-15C',2,'Eagle-1',225,1.6,25200,45,6},
    {102,'F-15C',2,'Eagle-1',315,3.0,24600,45,6},
    {103,'F-15C',2,'Eagle-1',300,3.4,24400,45,6},
    {201,'E-3A',2,'Overlord',225,30,30000,135,26},
    {202,'F-16C_50',2,'Viper-2',95,22,20000,90,59},
    {203,'F-16C_50',2,'Viper-2',100,23,20500,90,59},
    {301,'MiG-29S',1,'Bandit-1',40,34,28000,225,50},
    {302,'MiG-29S',1,'Bandit-1',44,35,27000,225,50},
    {303,'Su-27',1,'Bandit-2',20,44,32000,200,3},
    {304,'Su-27',1,'Bandit-2',30,70,33000,200,3},
    {401,'Mi-8MT',0,'Civil',80,14,3000,300,153},
    {402,'An-26B',1,'Cargo',350,27,18000,90,7},
}
local names={[6]='F-15C',[26]='E-3A',[59]='F-16C_50',[50]='MiG-29S',[3]='Su-27',[153]='Mi-8MT',[7]='An-26B',
    [100]='AIM-120C',[101]='AIM-7M',[102]='AIM-9M',[103]='Fuel tank 610 gal'}
function LoGetNameByType(a,b,c,d) return names[d] end
local objects={}
objects[1]={Name='F-15C',CoalitionID=2,GroupName='Eagle-1',Type={level1=1,level2=1,level3=1,level4=6},Position=own,Heading=own_heading}
for _,u in ipairs(units) do
    objects[u[1]]={Name=u[2],CoalitionID=u[3],GroupName=u[4],UnitName=u[4]..'-'..u[1],
        Type={level1=1,level2=(u[2]=='Mi-8MT') and 2 or 1,level3=1,level4=u[9]},
        Position=place(u[5],u[6],u[7]),Heading=math.rad(u[8])}
end
-- Ground air defence and ships. {id, name, side, group, brg, nm, radar_active(nil = no flag), level1}
local ground={
    {501,'S-300PS 5P85C ln',1,'SA10-North',60,70,nil},{502,'S-300PS 5P85C ln',1,'SA10-North',60.3,70.2,nil},
    {503,'S-300PS 40B6M tr',1,'SA10-North',60.1,70.1,true},{504,'S-300PS 64H6E sr',1,'SA10-North',59.8,69.8,true},
    {511,'SA-11 Buk LN 9A310M1',1,'SA11-A',20,45,true},{512,'SA-11 Buk LN 9A310M1',1,'SA11-A',20.4,45.2,true},
    {513,'SA-11 Buk SR 9S18M1',1,'SA11-A',20.2,45.1,true},
    {521,'Kub 2P25 ln',1,'SA6-Quiet',350,28,nil},{522,'Kub 2P25 ln',1,'SA6-Quiet',350.5,28.2,nil},
    {523,'Kub 1S91 str',1,'SA6-Quiet',350.2,28.1,false},
    {531,'Tor 9A331',1,'SA15-Close',30,5,true},
    {541,'1L13 EWR',1,'EWR-East',90,60,true},
    {551,'S_75M_Volhov',1,'SA2-NoRadar',100,35,nil},{552,'S_75M_Volhov',1,'SA2-NoRadar',100.3,35.1,nil},
    {561,'Patriot ln',2,'Blue-PAT',220,20,nil},{562,'Patriot str',2,'Blue-PAT',220.2,20.1,true},
    {571,'ZSU-23-4 Shilka',1,'AAA',40,30,true},
    {581,'MOSCOW',1,'Red-Navy',80,75,true,3},
    {591,'TICONDEROG',2,'Blue-Navy',200,40,true,3},
}
for _,g in ipairs(ground) do
    objects[g[1]]={Name=g[2],CoalitionID=g[3],GroupName=g[4],Type={level1=g[8] or 2,level2=16,level3=1,level4=1},
        Position=place(g[5],g[6],0),Heading=math.rad(90),Flags=g[7]~=nil and {RadarActive=g[7]} or {}}
end
local function target(id,flags)
    local o=objects[id];local dx,dz=o.Position.x-own.x,o.Position.z-own.z
    local brg=math.atan2(dz,dx)-own_heading
    return {ID=id,type=o.Type,distance=math.sqrt(dx*dx+dz*dz),fim=brg,fin=0.02,flags=flags,
        course=o.Heading,position={p=o.Position},convergence_velocity=520,
        velocity={x=240*math.cos(o.Heading),y=0,z=240*math.sin(o.Heading)},CoalitionID=nil}
end
local scan={target(301,2),target(302,2),target(303,2),target(402,2)}
local locks={}
local submode='TWS'
if scenario=='tws' or scenario=='denied' or scenario=='sensor' then
    -- The primary as FC3 hands it out: the record plus its launch zone.
    locks={{target=target(301,2+8),DLZ={RAERO=74000,RPI=61000,RTR=27000,RMIN=900}},{target=target(302,2+32),DLZ={}}}
elseif scenario=='twsfc3' then
    -- FC3 as seen in the MiG-29's dump: a lock carries only the TWS track bit
    -- (0x20); three TWS-designated targets, each with its own zone, primary first.
    locks={{target=target(301,32),DLZ={RAERO=74000,RPI=61000,RTR=27000,RMIN=900}},
        {target=target(302,32),DLZ={RAERO=52000,RPI=41000,RTR=18000,RMIN=900}},
        {target=target(303,32),DLZ={RAERO=47000,RPI=38000,RTR=16000,RMIN=900}}}
elseif scenario=='twszone' then
    -- Two designated targets, only the second carrying a launch zone.
    locks={target(303,32),{target=target(302,32),DLZ={RAERO=52000,RPI=41000,RTR=18000,RMIN=900}}}
elseif scenario=='stt' then
    locks={target(301,2+8)};submode='STT'
end
SIM={t=0}
function LoGetModelTime() return SIM.t end
function LoGetSelfData() return {Name='F-15C',CoalitionID=2,GroupName='Eagle-1',Heading=own_heading,Pitch=0.02,Bank=0,Position=own} end
function LoGetMagneticYaw() return own_heading-DECL end
function LoIsSensorExportAllowed() return scenario~='denied' end
function LoIsOwnshipExportAllowed() return true end
function LoIsObjectExportAllowed() return scenario~='sensor' and scenario~='denied' end
function LoGetPlayerPlaneId() return 1 end
function LoGetWorldObjects(kind) assert(kind=='units');return objects end
function LoGetObjectById(id) return objects[id] end
function LoGetTargetInformation() return scan end
function LoGetLockedTargetInformation() return locks end
local function ecm_on() if os.getenv('F15_ECM')=='none' then return nil end return scenario=='tws' end
function LoGetSightingSystemInfo()
    return {Manufacturer='USA',radar_on=true,optical_system_on=false,scale={distance=40*NM,azimuth=math.rad(60)},
        ScanZone={position={azimuth=0,elevation=0},size={azimuth=math.rad(60),elevation=math.rad(10)},
            -- altitude coverage only on request (it feeds the TDC convention votes of the cursor tests)
            coverage_H=os.getenv('F15_SIGHT_COV') and {min=1200,max=14000} or nil},
        TDC={x=0.12,y=0.55},LaunchAuthorized=scenario=='tws' or scenario=='twsfc3',PRF={current='HI',selection='ILV'},
        -- ECM: on in the tws scenario, off elsewhere; F15_ECM=none leaves the field out
        ECM_on=ecm_on()}
end
-- failure lamps: F15_ECM=fail lights the ECM failure lamp
function LoGetMCPState() return {ECMFailure=os.getenv('F15_ECM')=='fail',RadarFailure=false} end
function LoGetNavigationInfo() return {SystemMode={master='BVR',submode=submode}} end
-- F15_PAYLOAD=fc3: the loadout of the manual's MPCD figure, listed in FC3's
-- own station order (pairs from both ends of the ME numbering: 1/2 = ME 1/11,
-- 3/4 = 2/10, 5/6 = 3/9, 7 = 4, 8 = 8, 9 = 5, 10 = 7, 11 = 6), 64 chaff, 32 flares;
-- F15_PAYLOAD_SEL=<index> selects another station (5: an AIM-9)
local fc3_payload=os.getenv('F15_PAYLOAD')=='fc3'
function LoGetSnares() if fc3_payload then return {chaff=64,flare=32} end return {chaff=60,flare=58} end
function LoGetPayloadInfo()
    local function st(l4,count) return {CLSID='{X}',container=false,count=count,weapon={level1=4,level2=4,level3=7,level4=l4}} end
    local tank={CLSID='{T}',container=false,count=1,weapon={level1=1,level2=3,level3=43,level4=103}}
    if fc3_payload then
        local empty={CLSID='',container=false,count=0,weapon={level1=0,level2=0,level3=0,level4=0}}
        return {CurrentStation=tonumber(os.getenv('F15_PAYLOAD_SEL') or '') or 1,Stations={st(100,1),st(100,1),empty,empty,st(102,1),st(102,1),st(101,1),st(101,1),st(101,1),st(101,1),tank},Cannon={shells=940}}
    end
    -- F-15C stations 1-11: wing rails 1/3 and 9/11, wing tanks 2/10, fuselage 4/5 and 7/8, centre line 6
    return {CurrentStation=3,Stations={st(102,1),tank,st(100,1),st(100,1),st(101,1),tank,st(101,1),st(100,1),st(100,1),tank,st(102,1)},Cannon={shells=940}}
end
-- RWR picture: {id, azimuth deg from the nose, power, priority, signal, type}
local emitters={
    {301,-5,0.80,150,'lock',{1,1,1,50}},           -- MiG-29S radar locked on
    {303,-25,0.55,100,'scan',{1,1,1,3}},           -- Su-27 search
    {511,-25,0.60,120,'scan',{2,16,101,27}},       -- SA-11 search, same bearing as the Su-27
    {503,15,0.40,200,'missile_radio_guided',{2,16,101,9}}, -- SA-10 guiding a missile
    {541,45,0.30,20,'scan',{2,16,101,101}},        -- EWR
    {581,35,0.35,90,'scan',{3,12,11,1}},           -- ship
}
function LoGetTWSInfo()
    if scenario=='sensor' or scenario=='denied' then return nil end
    local list={}
    for _,e in ipairs(emitters) do
        list[#list+1]={ID=e[1],Azimuth=math.rad(e[2]),Power=e[3],Priority=e[4],SignalType=e[5],
            Type={level1=e[6][1],level2=e[6][2],level3=e[6][3],level4=e[6][4]}}
    end
    return {Mode=0,Emitters=list}
end
function LoGetEngineInfo()
    return {RPM={left=86.4,right=86.1},Temperature={left=724,right=719},FuelConsumption={left=0.52,right=0.51},
        fuel_internal=4950,fuel_external=1820}
end
function LoGetTrueAirSpeed() return 255 end
-- indicator text as the export API lists it (layout as DCS prints it)
function list_indication(i) if i==0 then return '-----------------------------------------\nTOF\n98\n' end return '' end
function LoGetVectorVelocity() return {x=240*math.cos(own_heading),y=0,z=240*math.sin(own_heading)} end
local route_pts={{2,60,30},{3,40,55},{4,10,75},{5,330,60},{6,300,40},{7,270,25},{8,240,15}}
function LoGetRoute()
    local list={}
    for i,r in ipairs(route_pts) do
        list[i]={this_point_num=r[1],world_point=place(r[2],r[3],0),next_point_num=route_pts[i+1] and route_pts[i+1][1] or -1}
    end
    return {goto_point=list[1],route=list}
end
if scenario=='mig' then function LoGetSelfData() return {Name='MiG-29S',Position=own,Heading=0} end end
-- Bullseye file as written by the GameGUI hook: blue bullseye 46 NM at 250 true from ownship.
local bull=place(250,46,0)
S.write(S.WRITEDIR..'Logs/F15DL_bullseye_v1.txt',string.format('F15BULL1 - - %.1f %.1f\n',bull.x,bull.z))
SIM.S=S
SIM.objects=objects
SIM.place=place
return SIM
