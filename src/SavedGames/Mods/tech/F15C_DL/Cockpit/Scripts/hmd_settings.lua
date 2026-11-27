-- HMD settings = Cockpit/Scripts/hmd_config.lua plus the optional user file
-- <mod>/hmd_user.lua. The user file is read as data: loaded with an empty
-- environment where loadfile/setfenv exist, so it can only return a table;
-- only numeric fields that already exist are taken, within sane limits.
local LIMITS={cockpit_blank={0,1},cockpit_el0={0,60},cockpit_slope={0,1},contact_fov={3,30},hud_center_down={0,10},hud_radius={0,20},hud_td_radius={0,20},dlz_x={-200,200},dlz_y={-200,200},dlz_height={30,200},
    bias_x={-60,60},bias_y={-60,60},stroke={0.5,4},text={5,20},label={4,16},small={4,14}}
local function read_table(path)
    if loadfile then
        local chunk=loadfile(path)
        if not chunk then return nil end
        if setfenv then setfenv(chunk,{}) end
        local ok,t=pcall(chunk)
        return ok and t or nil
    end
    local ok,t=pcall(dofile,path)
    return ok and t or nil
end
return function(scripts,mod_root)
    local cfg=dofile(scripts.."hmd_config.lua")
    local user=read_table(mod_root.."hmd_user.lua")
    local used={}
    if type(user)=="table" then
        for k,v in pairs(user) do
            local lim=LIMITS[k]
            if lim and type(v)=="number" and v==v then
                cfg[k]=math.max(lim[1],math.min(lim[2],v))
                used[#used+1]=k
            end
        end
    end
    table.sort(used)
    cfg.user_fields=used
    return cfg
end
