-- Mod options (Options -> MODS -> F-15C DL), read as data from
-- Saved Games/DCS/Config/options.lua: options.plugins.F15C_DL.
--   iews  1 = right display is the F-15J IEWS panel with RWR / ADI, 0 = stock TEWS
--   map   1 = TSD map from the theatre's raster charts, 0 = no map (symbols only)
--   vsd   1 = FC3's own radar picture in the VSD housing with the datalink layer,
--         2 = the plugin's own VSD in the housing, 0 = FC3's VSD as it is
--   hudf  1 = HUD filter: a dark half-transparent sheet in front of the HUD
--         glass (panel model *_HUDF), 0 = none
return function()
    local out={iews=1,map=1,vsd=1,hudf=1}
    local ok_lfs,lfs=pcall(require,"lfs")
    if not ok_lfs or not lfs or not loadfile then return out end
    local chunk=loadfile(lfs.writedir().."Config/options.lua")
    if not chunk then return out end
    local env={}
    if setfenv then setfenv(chunk,env) end
    if not pcall(chunk) then return out end
    local o=env.options
    local p=type(o)=="table" and type(o.plugins)=="table" and o.plugins.F15C_DL
    if type(p)=="table" then
        local i,m,v,h=tonumber(p.f15dl_iews),tonumber(p.f15dl_map),tonumber(p.f15dl_vsd),tonumber(p.f15dl_hudf)
        if i==0 or i==1 then out.iews=i end
        if m==0 or m==1 then out.map=m end
        if v==0 or v==1 or v==2 then out.vsd=v end
        if h==0 or h==1 then out.hudf=h end
    end
    return out
end
