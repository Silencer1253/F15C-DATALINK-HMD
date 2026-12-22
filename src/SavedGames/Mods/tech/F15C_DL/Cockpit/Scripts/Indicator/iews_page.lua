-- Right display (2.0) on the F-15J IEWS panel (IEWS mod by Misuta-T, used
-- with permission): RWR (F-15E TEWS style), ADI or ENG (F-15E MPD ADI and
-- ENGINE formats). Bottom-row display buttons: 8 RWR, 7 ADI, 9 ENG; the
-- page shown is boxed.
-- 1 DU = 55 mm: the IEWS glass is +-0.055 m, as the IEWS mod draws it.
dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(METERS)
local base=LockOn_Options.script_path
local cfg=dofile(base.."config.lua")
local L=dofile(base.."Indicator/lib.lua")
L.setup({width=0.110,height=0.110})

local root=CreateElement "ceSimple"
root.name="F15IW_ROOT";root.collimated=false
Add(root);L.count=L.count+1
L.mesh("F15IW_BG","F15IW_ROOT",{{-L.m(1),L.m(1)},{L.m(1),L.m(1)},{L.m(1),-L.m(1)},{-L.m(1),-L.m(1)}},{0,1,2,0,2,3},{0,0,0,255},nil,nil,true)
local p,c=L.gate({{"F15IW_PAGE",.9,1.1}})
L.node("F15IW_RWR","F15IW_ROOT",{0,0},p,c)
p,c=L.gate({{"F15IW_PAGE",1.9,2.1}})
L.node("F15IW_ADI","F15IW_ROOT",{0,0},p,c)
p,c=L.gate({{"F15IW_PAGE",2.9,3.1}})
L.node("F15IW_ENG","F15IW_ROOT",{0,0},p,c)

local function build(file,...) return dofile(base.."Indicator/"..file)(L,cfg,...) end
build("iews_rwr.lua")
build("iews_adi.lua")
build("iews_eng.lua")

-- Page legends at the bottom-row buttons (IEWS numbering: 6-10 right to left).
L.LEGEND=0.060
local Y=-0.925
L.legend("F15IW_LEG_RWR","F15IW_ROOT",0.000,Y,"RWR",nil,{{"F15IW_PAGE",.9,1.1}})
L.legend("F15IW_LEG_ADI","F15IW_ROOT",0.287,Y,"ADI",nil,{{"F15IW_PAGE",1.9,2.1}})
L.legend("F15IW_LEG_ENG","F15IW_ROOT",-0.285,Y,"ENG",nil,{{"F15IW_PAGE",2.9,3.1}})
if log and log.write then
    log.write("F15DL",log.INFO,string.format("IEWS display v%s built: %d elements",cfg.version,L.count))
end
