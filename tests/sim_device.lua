-- Runs the cockpit device against the files produced by sim_export.lua.
-- usage: lua5.1 sim_device.lua <out_params.json> [commands...]
-- commands: range+ range- cycle page toggle cal item left right up down save reset thrt center hold:<dir>:<sec>
local S=dofile((os.getenv('F15_ROOT') or '..')..'/tests/stub_common.lua')
local out=arg[1] or (os.getenv('F15_ROOT') or '..')..'/sim/params.json'
PARAMS={}
local listened={}
function get_param_handle(name)
    return {set=function(_,v) PARAMS[name]=v end,get=function() return PARAMS[name] or 0 end}
end
function GetSelf() return {listen_command=function(_,c) listened[#listened+1]=c end} end
function make_default_activity(dt) assert(dt==0.05) end
local base={heading=math.rad(45),alt=7620,ias=350/1.943844}
function get_base_data()
    return {getMagneticHeading=function() return base.heading end,getHeading=function() return base.heading end,
        getBarometricAltitude=function() return base.alt end,getIndicatedAirSpeed=function() return base.ias end}
end
dofile(S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/Systems/f15dl_device.lua')
post_initialize()
assert(#listened==45,'listened '..#listened)
for _=1,10 do update() end
local CMD={toggle=32400,page=32401,cycle=32402,['range+']=32403,['range-']=32404,cal=32405,item=32406,
    left=32407,right=32408,up=32409,down=32410,save=32411,reset=32412,thrt=32413,center=32414,
    armt=32421,sit=32422,tsd=32423,fmt=32424,map=32425,brt=32426}
for n=1,20 do CMD['pb'..n]=32449+n end
local HELD={left=32417,right=32418,up=32419,down=32420}
for i=2,#arg do
    local a=arg[i]
    local dir,sec=a:match('^hold:(%a+):([%d%.]+)$')
    if dir then
        SetCommand(CMD[dir],1)
        for _=1,math.floor(tonumber(sec)/0.05+.5) do SetCommand(HELD[dir],1);update() end
    else
        assert(CMD[a],'unknown command '..a)
        SetCommand(CMD[a],1)
    end
    update()
end
for _=1,4 do update() end
for _,l in ipairs(S.logs) do print('LOG',l) end
S.write(out,S.json(PARAMS))
local keys={}
for k,v in pairs(PARAMS) do if not k:match('^F15DL_T%d+_') and not k:match('^F15DL_TYPE_C') then keys[#keys+1]=k end end
table.sort(keys)
for _,k in ipairs(keys) do io.write(string.format('%-22s %s\n',k,tostring(PARAMS[k]))) end
local label=''
for i=1,10 do label=label..string.char(PARAMS['F15DL_TYPE_C'..i] or 32) end
print('TYPE ['..label..']')
for i=1,16 do
    if (PARAMS['F15DL_T'..i..'_ON'] or 0)>0.5 then
        print(string.format('slot %2d cls %d x %.3f y %.3f rot %.2f cv %d alt %d av %d rdr %d num %d',i,
            PARAMS['F15DL_T'..i..'_CLS'],PARAMS['F15DL_T'..i..'_X'],PARAMS['F15DL_T'..i..'_Y'],PARAMS['F15DL_T'..i..'_ROT'],
            PARAMS['F15DL_T'..i..'_CV'],PARAMS['F15DL_T'..i..'_ALT'],PARAMS['F15DL_T'..i..'_AV'],PARAMS['F15DL_T'..i..'_RDR'],PARAMS['F15DL_T'..i..'_NUM']))
    end
end
