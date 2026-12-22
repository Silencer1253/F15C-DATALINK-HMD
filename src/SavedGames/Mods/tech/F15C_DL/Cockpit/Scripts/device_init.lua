dofile(LockOn_Options.script_path.."devices.lua")
if get_aircraft_type()=="F-15C" then
    local S=LockOn_Options.script_path
    local opt=dofile(S.."options.lua")()
    -- Panel model with the clickable button boxes (and, with the IEWS option,
    -- the F-15J IEWS display over the TEWS): mainpanel_init.lua.
    MainPanel={"ccMainPanel",S.."mainpanel_init.lua",{}}
    creators={[devices.F15DL]={"avLuaDevice",S.."Systems/f15dl_device.lua"},
        [devices.F15HMD]={"avLuaDevice",S.."Systems/hmd_device.lua"}}
    indicators={{"ccIndicator",S.."Indicator/mpcd_init.lua",devices.F15DL}}
    -- 2.0: the VSD housing (upper left) over FC3's radar display, drawn after
    -- the post effects like the PACS page; its parameters come from device 110.
    -- Option 1 adds the datalink layer on FC3's own radar viewport.
    if opt.vsd==1 or opt.vsd==2 then
        indicators[#indicators+1]={"ccIndicator",S.."Indicator/vsd_init.lua",devices.F15DL}
    end
    -- (No connector list: connectors are looked up in the main panel model,
    -- the plugin's own, which has no RADAR-PLASHKA; the page sets its pose.)
    if opt.vsd==1 then
        indicators[#indicators+1]={"ccIndicator",S.."Indicator/vsd_dl_init.lua",devices.F15DL}
    end
    if opt.iews==1 then
        creators[devices.F15IEWS]={"avLuaDevice",S.."Systems/iews_device.lua"}
        indicators[#indicators+1]={"ccIndicator",S.."Indicator/iews_init.lua",devices.F15IEWS,
            {{"TEWS-PLASHKA-CENTER","TEWS-PLASHKA-DOWN","TEWS-PLASHKA-RIGHT"},{sx_l=0,sy_l=0,sz_l=0}}}
    end
    -- The helmet display last: drawn after the displays above (2.0: the VSD
    -- frame covered it while looking at the VSD).
    indicators[#indicators+1]={"ccIndicator",S.."Indicator/hmd_init.lua",devices.F15HMD}
end
