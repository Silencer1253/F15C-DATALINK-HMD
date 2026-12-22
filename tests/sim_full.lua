-- Export + cockpit device running together at 20 Hz on one scenario.
-- usage: lua5.1 sim_full.lua <scenario> <out.json> [step:command ...]
SCENARIO=arg[1]
local SIM=dofile((os.getenv('F15_ROOT') or '..')..'/tests/scenario.lua')
local S=SIM.S
PARAMS={}
function get_param_handle(name) return {set=function(_,v) PARAMS[name]=v end,get=function() return PARAMS[name] or 0 end} end
function GetSelf() return {listen_command=function() end} end
function make_default_activity() end
function get_base_data()
    return {getMagneticHeading=function() return math.rad(45) end,getHeading=function() return math.rad(45) end,
        getBarometricAltitude=function() return 7620 end,getIndicatedAirSpeed=function() return 350/1.943844 end}
end
for _,name in ipairs({'F15DL_tracks_v1.txt','F15DL_status_v1.txt','F15DL_radar_v1.txt','F15DL_threats_v1.txt'}) do os.remove(S.WRITEDIR..'Logs/'..name) end
F15DL_EXPORT_INSTALLED=nil;LuaExportAfterNextFrame=nil
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/f15dl_export.lua')
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/Systems/f15dl_device.lua')
post_initialize()
local CMD={toggle=32400,page=32401,cycle=32402,['range+']=32403,['range-']=32404,cal=32405,item=32406,
    left=32407,right=32408,up=32409,down=32410,save=32411,reset=32412,thrt=32413,center=32414,
    armt=32421,sit=32422,tsd=32423,fmt=32424,map=32425,brt=32426}
for n=1,20 do CMD['pb'..n]=32449+n end
local plan={}
for i=3,#arg do local step,c,v=arg[i]:match('^(%d+):([%w%+%-]+):?(%d*)$');plan[#plan+1]={tonumber(step),c,v~='' and tonumber(v) or 1} end
local steps=60
for _,p in ipairs(plan) do steps=math.max(steps,p[1]+20) end
for step=1,steps do
    SIM.t=step*0.05
    LuaExportAfterNextFrame()
    for _,p in ipairs(plan) do if p[1]==step then SetCommand(CMD[p[2]],p[3]) end end
    update()
end
S.write(arg[2],S.json(PARAMS))
for _,l in ipairs(S.logs) do print('LOG',l) end
print(string.format('VIS %s PAGE %s RNG %s DCTR %s THRT %s SRC %s COUNT %s SCAN %s/%s LOCK %s LEN %.3f RMODE %s THR %s ROUTE %s BULL %s',
    PARAMS.F15DL_VIS,PARAMS.F15DL_PAGE,PARAMS.F15DL_RNG,PARAMS.F15DL_DCTR,PARAMS.F15DL_THRT,PARAMS.F15DL_SRC,PARAMS.F15DL_COUNT,
    PARAMS.F15DL_L1_ON,PARAMS.F15DL_L2_ON,PARAMS.F15DL_L3_ON,PARAMS.F15DL_L3_LEN or 0,PARAMS.F15DL_RMODE,PARAMS.F15DL_THR_COUNT,
    PARAMS.F15DL_ROUTE_N,PARAMS.F15DL_BULL_ON))
local on=0
for i=1,12 do if PARAMS['F15DL_TH'..i..'_ON']==1 then
    local d=0;for k=1,64 do d=d+(PARAMS['F15DL_TH'..i..'_D'..k] or 0) end
    print(string.format('  ring %2d code %3d color %d x %.3f y %.3f r %.3f label %d dashes %d',i,PARAMS['F15DL_TH'..i..'_CODE'],
        PARAMS['F15DL_TH'..i..'_C'],PARAMS['F15DL_TH'..i..'_X'],PARAMS['F15DL_TH'..i..'_Y'],PARAMS['F15DL_TH'..i..'_R'],PARAMS['F15DL_TH'..i..'_LBL'],d))
end end
print(string.format('CAL active %s item %s dx %.2fmm dy %.2fmm dz %.2fmm roll %.2f pitch %.2f yaw %.2f saved %s',
    PARAMS.F15DL_CAL_ACTIVE,PARAMS.F15DL_CAL_ITEM,PARAMS.F15DL_CAL_DX_MM,PARAMS.F15DL_CAL_DY_MM,PARAMS.F15DL_CAL_DZ_MM,
    PARAMS.F15DL_CAL_ROLL_DEG,PARAMS.F15DL_CAL_PITCH_DEG,PARAMS.F15DL_CAL_YAW_DEG,PARAMS.F15DL_CAL_SAVED))
