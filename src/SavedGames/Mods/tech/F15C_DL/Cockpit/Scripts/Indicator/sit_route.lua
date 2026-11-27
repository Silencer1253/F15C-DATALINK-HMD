-- Route steerpoints (white): large circle = current steerpoint, small circles
-- = the next five. Bullseye: white circle with a centre dot.
return function(L,cfg)
local S="F15DL_SIT"
for i=1,cfg.route_points do
    local prefix="F15DL_S"..i.."_"
    local node=L.mover(prefix.."POS",S,prefix.."X",prefix.."Y",{{prefix.."ON",.5,1.5}})
    L.line(prefix.."RING",node,L.circle(0,0,i==1 and 0.050 or 0.028,i==1 and 32 or 20),L.WHITE)
end
local node=L.mover("F15DL_BULL_POS",S,"F15DL_BULL_X","F15DL_BULL_Y",{{"F15DL_BULL_ON",.5,1.5}})
L.line("F15DL_BULL_RING",node,L.circle(0,0,0.040,28),L.WHITE)
L.fill("F15DL_BULL_DOT",node,{{-0.008,-0.008},{0.008,-0.008},{0.008,0.008},{-0.008,0.008}},L.WHITE)
end
