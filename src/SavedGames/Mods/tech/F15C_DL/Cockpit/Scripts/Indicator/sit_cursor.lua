-- Radar acquisition cursor on the SIT (RWS/TWS): two short bars like the
-- TDC on the radar display, the altitude coverage at the cursor range beside
-- it (thousands of feet, top over bottom), and a dotted ring on the track
-- next to the cursor - the one the target block describes when nothing is
-- locked. Drawn above the track symbols.
return function(L,cfg)
local S="F15DL_SITONLY" -- 2.0: SIT format only
local cur=L.mover("F15DL_CUR",S,"F15DL_CUR_X","F15DL_CUR_Y",{{"F15DL_CUR_ON",.5,1.5}})
L.line("F15DL_CUR_BARS",cur,{{-0.032,-0.042,-0.032,0.042},{0.032,-0.042,0.032,0.042}},L.WHITE,nil,nil,{width=0.00040})
local dy=0.032*math.max(1,0.85*L.TS)          -- rows apart with the text scale
L.value_text("F15DL_COV_HI",cur,0.052,dy,0.040,L.WHITE,"LeftCenter","%.0f","F15DL_COV_HI",{{"F15DL_COV_ON",.5,1.5}},L.PASSES_LIGHT)
L.value_text("F15DL_COV_LO",cur,0.052,-dy,0.040,L.WHITE,"LeftCenter","%.0f","F15DL_COV_LO",{{"F15DL_COV_ON",.5,1.5}},L.PASSES_LIGHT)
local hook=L.mover("F15DL_HK",S,"F15DL_HK_X","F15DL_HK_Y",{{"F15DL_HK_ON",.5,1.5}})
L.line("F15DL_HK_RING",hook,L.dotted_circle(0,0,0.078,10),L.WHITE,nil,nil,{nohalo=true,width=0.00036})
end
