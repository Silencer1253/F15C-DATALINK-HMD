-- SIT readouts in the F-15E layout (bearings magnetic, ranges NM):
--  top left      ownship -> primary target   (white)
--  top right     selected range (green), slot overflow (amber)
--  top centre    data source warning (RDR ONLY amber / NO DL red)
--  bottom left   C chaff F flares / A AIM-120 M AIM-7 S AIM-9 / bullseye -> target (amber)
--  bottom right  target identity, type, altitude, ground speed (contact colour);
--                CRSR above it when this is the track at the radar cursor
--                (nothing locked); bullseye -> ownship (cyan)
-- and the white ownship cross, drawn last.
return function(L,cfg,type_info)
local S="F15DL_SIT"
local T=0.052
L.br_text("F15DL_TBR",S,-0.80,0.905,T,L.WHITE,"F15DL_TBR_B","F15DL_TBR_R",{{"F15DL_TBR_ON",.5,1.5},{"F15DL_TGT_ON",.5,1.5}})
L.value_text("F15DL_RANGE",S,0.92,0.905,T,L.GREEN,"RightCenter","%.0f","F15DL_RNG",{})
L.value_text("F15DL_OVER",S,0.92,0.835,0.044,L.AMBER,"RightCenter","+%.0f","F15DL_OVER",{{"F15DL_OVER",.5,999999}})
L.text("F15DL_SRC_RDR",S,0,0.905,0.046,L.AMBER,"CenterCenter","RDR ONLY",nil,L.gate({{"F15DL_SRC",-.1,.1}}))
L.text("F15DL_SRC_NONE",S,0,0.905,0.046,L.RED,"CenterCenter","NO DL",nil,L.gate({{"F15DL_SRC",-1.1,-.9}}))

-- Bottom left: countermeasures, weapons, bullseye -> target.
L.value_text("F15DL_CHF",S,-0.92,-0.740,T,L.WHITE,"LeftCenter","C%.0f","F15DL_CHF",{{"F15DL_CHF_OK",.5,1.5}})
L.value_text("F15DL_FLR",S,-0.74,-0.740,T,L.WHITE,"LeftCenter","F%.0f","F15DL_FLR",{{"F15DL_FLR_OK",.5,1.5}})
local wpn={{"A","F15DL_W120",-0.92,3},{"M","F15DL_W7",-0.78,2},{"S","F15DL_W9",-0.64,1}}
for _,w in ipairs(wpn) do
    L.value_text("F15DL_WPN_"..w[1],S,w[3],-0.820,T,L.WHITE,"LeftCenter",w[1].."%.0f",w[2],{{"F15DL_W_OK",.5,1.5}})
    local p,c=L.gate({{"F15DL_W_OK",.5,1.5},{"F15DL_WSEL",w[4]-.1,w[4]+.1}})
    L.line("F15DL_WPN_SEL_"..w[1],S,L.box(w[3]+0.045,-0.820,0.058,0.034),L.WHITE,p,c,{nohalo=true})
end
L.br_text("F15DL_BT",S,-0.80,-0.900,T,L.AMBER,"F15DL_BT_B","F15DL_BT_R",{{"F15DL_BT_ON",.5,1.5},{"F15DL_TGT_ON",.5,1.5}})

-- Bottom right: target block in the contact colour, then bullseye -> ownship.
local X=0.92
L.node("F15DL_TGT",S,{0,0},{"F15DL_TGT_ON"},{{"parameter_in_range",0,.5,1.5}})
L.text("F15DL_TGT_CRSR","F15DL_TGT",X,-0.500,0.044,L.WHITE,"RightCenter","CRSR",nil,L.gate({{"F15DL_TGT_SRC",1.9,2.1}}))
local classes={{0,L.YELLOW,"UNKN"},{1,L.GREEN,"FRND"},{2,L.RED,"HSTL"},{3,L.CYAN,"FRND"}}
for _,cc in ipairs(classes) do
    local class,color,ident=cc[1],cc[2],cc[3]
    local node=L.node("F15DL_TGT_"..class,"F15DL_TGT",{0,0},{"F15DL_TGT_CLS"},{{"parameter_in_range",0,class-.1,class+.1}})
    L.text("F15DL_TGT_ID_"..class,node,X,-0.580,T,color,"RightCenter",ident)
    L.value_text("F15DL_TGT_ALT_"..class,node,X,-0.740,T,color,"RightCenter","%.1fK","F15DL_TGT_ALTK",{{"F15DL_TGT_ALT_OK",.5,1.5}})
    L.value_text("F15DL_TGT_GS_"..class,node,X,-0.820,T,color,"RightCenter","%.0fKT","F15DL_TGT_GS",{{"F15DL_TGT_GS_OK",.5,1.5}})
    -- type name: character bank, right-aligned by moving the bank left by its length
    local bank=L.mover("F15DL_TYPE_"..class,node,"F15DL_TYPE_X",nil,{{"F15DL_TYPE_ON",.5,1.5}})
    for slot=1,cfg.type_length do
        for k=1,#type_info.alphabet do
            local ch=type_info.alphabet:sub(k,k);local b=ch:byte()
            local p,c=L.gate({{"F15DL_TYPE_C"..slot,b-.1,b+.1}})
            L.text("F15DL_TYPE_"..class.."_"..slot.."_"..b,bank,X+(slot-0.5)*cfg.type_pitch,-0.660,cfg.type_size,color,"CenterCenter",ch,nil,p,c,L.PASS_ONE)
        end
    end
end
L.br_text("F15DL_BO",S,0.78,-0.900,T,L.CYAN,"F15DL_BO_B","F15DL_BO_R",{{"F15DL_BO_ON",.5,1.5}})

-- Ownship: white cross.
local own=L.mover("F15DL_OWN",S,nil,"F15DL_OWN_Y")
L.line("F15DL_OWN_CROSS",own,{{-0.048,0,0.048,0},{0,-0.048,0,0.058}},L.WHITE,nil,nil,{width=0.00040,boost=true})
end
