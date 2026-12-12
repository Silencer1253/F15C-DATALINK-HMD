-- HMD settings = Cockpit/Scripts/hmd_config.lua plus the optional user file
-- <mod>/hmd_user.lua. The user file is read as data: loaded with an empty
-- environment where loadfile/setfenv exist, so it can only return a table;
-- only numeric fields that already exist are taken, within sane limits.
-- The colour fields become H.color (lines) and H.text_color (characters).
local LIMITS={cockpit_blank={0,1},cockpit_el0={0,60},cockpit_slope={0,1},contact_fov={3,30},hud_center_down={0,10},hud_radius={0,20},hud_td_radius={0,20},dlz_x={-200,200},dlz_y={-200,200},dlz_height={30,200},
    dlz_scale_mode={0,1},bias_x={-60,60},bias_y={-60,60},scale={0.6,2.5},stroke={0.5,4},text={5,20},label={4,16},small={4,14},
    color_r={0,255},color_g={0,255},color_b={0,255},brightness={40,600},text_brightness={40,600}}
local WHOLE={cockpit_blank=true,dlz_scale_mode=true,color_r=true,color_g=true,color_b=true,brightness=true,text_brightness=true}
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
                v=math.max(lim[1],math.min(lim[2],v))
                cfg[k]=WHOLE[k] and math.floor(v+0.5) or v
                used[#used+1]=k
            end
        end
    end
    table.sort(used)
    cfg.user_fields=used
    cfg.color={cfg.color_r,cfg.color_g,cfg.color_b,cfg.brightness}
    cfg.text_color={cfg.color_r,cfg.color_g,cfg.color_b,cfg.text_brightness}
    return cfg
end
