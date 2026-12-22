-- PACS legends shared by the formats (2.0), next to their clickable buttons:
--   bottom row  PB 6 ARMT  PB 7 SIT  PB 8 TSD   (the current format boxed;
--               SIT and TSD only: the ARMT format has the FC3 page's own
--               legends, its SIT on PB 10)
--   SIT + TSD   PB 1 THRT  PB 2 DCTR / CNTR  PB 15 range up  PB 14 range down
--               and the selected range at the top right
return function(L,cfg)
local PB=cfg.pb
local M="F15DL_MENU"
for i,f in ipairs({{6,"ARMT"},{7,"SIT"},{8,"TSD"}}) do
    L.legend("F15DL_LEG_FMT"..i,M,PB[f[1]][1],PB[f[1]][2],f[2],{{"F15DL_FMT",1.9,3.1}},{{"F15DL_FMT",i-.1,i+.1}})
end
local S="F15DL_SIT" -- SIT and TSD
L.legend("F15DL_LEG_THRT",S,PB[1][1],PB[1][2],"THRT",nil,{{"F15DL_THRT",.5,1.5}})
L.legend("F15DL_LEG_DCTR",S,PB[2][1],PB[2][2],"DCTR",{{"F15DL_DCTR",.5,1.5}})
L.legend("F15DL_LEG_CNTR",S,PB[2][1],PB[2][2],"CNTR",{{"F15DL_DCTR",-.5,.5}})
-- range arrows (filled triangles) and the range between them
local function arrow(name,pb,up)
    local x,y=PB[pb][1],PB[pb][2]
    local s=up and 1 or -1
    L.fill(name,S,{{x-0.034,y-0.026*s},{x+0.034,y-0.026*s},{x,y+0.030*s}},L.WHITE)
end
arrow("F15DL_RNG_UP",15,true)
arrow("F15DL_RNG_DN",14,false)
-- range: large, top right (F-15E SIT)
L.value_text("F15DL_RANGE",S,0.92,0.905,0.068,L.WHITE,"RightCenter","%.0f","F15DL_RNG",{})
end
