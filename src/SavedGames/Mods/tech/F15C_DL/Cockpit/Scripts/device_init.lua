dofile(LockOn_Options.script_path.."devices.lua")
if get_aircraft_type()=="F-15C" then
    creators={[devices.F15DL]={"avLuaDevice",LockOn_Options.script_path.."Systems/f15dl_device.lua"},
        [devices.F15HMD]={"avLuaDevice",LockOn_Options.script_path.."Systems/hmd_device.lua"}}
    indicators={{"ccIndicator",LockOn_Options.script_path.."Indicator/mpcd_init.lua",devices.F15DL},
        {"ccIndicator",LockOn_Options.script_path.."Indicator/hmd_init.lua",devices.F15HMD}}
end
