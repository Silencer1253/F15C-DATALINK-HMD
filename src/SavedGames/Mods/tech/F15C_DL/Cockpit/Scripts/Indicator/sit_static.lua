-- SIT frame in the F-15E style (2.0, as the F-15E SIT pictures):
--   DECENTERED: dashed range circle about the display centre (range = ownship
--     to its top) and a small compass rose around ownship
--   CENTERED:   large compass rose around ownship (range = its radius) and a
--     solid ring at half the range
-- Rose: 36 places every 10 degrees, N 3 6 E 12 15 S 21 24 W 30 33 at the
-- 30 degree places and ticks between; it turns with magnetic heading, the
-- labels stay upright. Legends next to their PACS buttons:
--   PB 3 DIAG   PB 13 L16 (boxed with datalink)   PB 10 RDR (boxed with radar on)
-- The range, its arrows (PB 14 / 15) and the format row (PB 6-8) are shared
-- with the TSD: pacs_menu.lua. Parent F15DL_SITONLY carries the SIT gate.
return function(L,cfg)
local S="F15DL_SITONLY"
local R=cfg.compass
local C={235,235,235,255}
-- range circle (DECENTERED)
local p,c=L.gate({{"F15DL_DCTR",.5,1.5}})
L.line("F15DL_RANGE_CIRCLE",S,L.dotted_circle(0,0,R,40),C,p,c,{nohalo=true,width=0.00034})
-- half-range ring (CENTERED)
p,c=L.gate({{"F15DL_DCTR",-.5,.5}})
L.line("F15DL_HALF_RING",S,L.circle(0,0,R*0.47,72),C,p,c,{nohalo=true,width=0.00030})
local labels={[0]="N",[3]="3",[6]="6",[9]="E",[12]="12",[15]="15",[18]="S",[21]="21",[24]="24",[27]="W",[30]="30",[33]="33"}
local function rose(tag,radius,size,dctr)
    local own=L.mover("F15DL_ROSE_OWN_"..tag,S,nil,"F15DL_OWN_Y",{{"F15DL_DCTR",dctr-.5,dctr+.5}})
    local node=L.node("F15DL_ROSE_"..tag,own,{0,0},{"F15DL_HDG"},{{"rotate_using_parameter",0,math.pi/180}})
    local ticks={}
    for i=0,35 do
        local t=math.rad(i*10)
        if labels[i] then
            L.text("F15DL_ROSE_"..tag.."_"..i,node,radius*math.sin(t),radius*math.cos(t),size,C,"CenterCenter",labels[i],nil,
                {"F15DL_HDG"},{{"rotate_using_parameter",0,-math.pi/180}},L.PASSES_LIGHT)
        else
            local a,b=radius-size*0.30,radius+size*0.30
            ticks[#ticks+1]={a*math.sin(t),a*math.cos(t),b*math.sin(t),b*math.cos(t)}
        end
    end
    L.line("F15DL_ROSE_"..tag.."_TICKS",node,ticks,C,nil,nil,{nohalo=true,width=0.00034})
end
rose("D",0.40,0.046,1)
rose("C",R,0.052,0)

local PB=cfg.pb
L.legend("F15DL_LEG_DIAG",S,PB[3][1],PB[3][2],"DIAG")
L.legend("F15DL_LEG_L16",S,PB[13][1],PB[13][2],"L16",nil,{{"F15DL_SRC",.5,1.5}})
L.legend("F15DL_LEG_RDR",S,PB[10][1],PB[10][2],"RDR",nil,{{"F15DL_RADAR_ON",.5,1.5}})
end
