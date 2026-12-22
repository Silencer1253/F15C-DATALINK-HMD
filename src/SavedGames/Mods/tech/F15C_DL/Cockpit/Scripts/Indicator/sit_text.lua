-- SIT readouts in the F-15E SIT layout (2.0; bearings magnetic, ranges NM):
--  top right     range (pacs_menu.lua), below it ownship -> primary target
--                (cyan), slot overflow (amber)
--  top centre    data source warning (RDR ONLY amber / NO DL red)
--  top left      target block in the contact colour: identity (CRSR beside it
--                when this is the track at the radar cursor, nothing locked),
--                type, altitude, ground speed
--  bottom left   weapons A AIM-120 / M AIM-7 / S AIM-9 (selected one boxed),
--                G gun rounds
--  bottom right  C chaff / F flares (green), bullseye -> ownship (cyan),
--                bullseye -> target (amber)
-- and the ownship symbol, drawn last.
return function(L,cfg,type_info)
local S="F15DL_SIT"
local T=0.052
-- text scale (L.TS, set by the page from config pacs_text): rows and boxes
-- that hold text grow with it; STEP = row pitch
local K=L.TS
local STEP=0.08*math.max(1,0.85*K)
local W=math.max(0,K-1)                      -- extra width per unit of base size
-- under the range (0.068 high at 0.905, pacs_menu.lua)
local YT=0.905-0.47*(0.068+T)*K-0.018
L.br_text("F15DL_TBR",S,0.76-0.10*W,YT,T,L.CYAN,"F15DL_TBR_B","F15DL_TBR_R",{{"F15DL_TBR_ON",.5,1.5},{"F15DL_TGT_ON",.5,1.5}})
L.value_text("F15DL_OVER",S,0.92,YT-STEP,0.044,L.AMBER,"RightCenter","+%.0f","F15DL_OVER",{{"F15DL_OVER",.5,999999}})
L.text("F15DL_SRC_RDR",S,0,0.835,0.046,L.AMBER,"CenterCenter","RDR ONLY",nil,L.gate({{"F15DL_SRC",-.1,.1}}))
L.text("F15DL_SRC_NONE",S,0,0.835,0.046,L.RED,"CenterCenter","NO DL",nil,L.gate({{"F15DL_SRC",-1.1,-.9}}))

-- Bottom left: weapons, then gun rounds.
local X0=-0.84
local YB=-0.80                                -- bottom row
local wpn={{"A","F15DL_W120",YB+3*STEP,3},{"M","F15DL_W7",YB+2*STEP,2},{"S","F15DL_W9",YB+STEP,1}}
for _,w in ipairs(wpn) do
    L.value_text("F15DL_WPN_"..w[1],S,X0,w[3],T,L.WHITE,"LeftCenter",w[1].."%.0f",w[2],{{"F15DL_W_OK",.5,1.5}})
    local p,c=L.gate({{"F15DL_W_OK",.5,1.5},{"F15DL_WSEL",w[4]-.1,w[4]+.1}})
    L.line("F15DL_WPN_SEL_"..w[1],S,L.box(X0+0.05*K,w[3],0.072*K,0.036*K),L.WHITE,p,c,{nohalo=true})
end
L.value_text("F15DL_WPN_G",S,X0,YB,T,L.WHITE,"LeftCenter","G%.0f","F15DL_GUN",{{"F15DL_W_OK",.5,1.5},{"F15DL_GUN",-.5,99999}})

-- Bottom right: countermeasures, bullseye -> ownship, bullseye -> target.
local XR=0.88
local XD=0.74-0.10*W                          -- bearing-range dash
L.value_text("F15DL_CHF",S,XR,YB+3*STEP,T,L.GREEN,"RightCenter","C %.0f","F15DL_CHF",{{"F15DL_CHF_OK",.5,1.5}})
L.value_text("F15DL_FLR",S,XR,YB+2*STEP,T,L.GREEN,"RightCenter","F %.0f","F15DL_FLR",{{"F15DL_FLR_OK",.5,1.5}})
L.br_text("F15DL_BO",S,XD,YB+STEP,T,L.CYAN,"F15DL_BO_B","F15DL_BO_R",{{"F15DL_BO_ON",.5,1.5}})
L.br_text("F15DL_BT",S,XD,YB,T,L.AMBER,"F15DL_BT_B","F15DL_BT_R",{{"F15DL_BT_ON",.5,1.5},{"F15DL_TGT_ON",.5,1.5}})

-- Top left: target block in the contact colour.
local X=-0.84
L.node("F15DL_TGT",S,{0,0},{"F15DL_TGT_ON"},{{"parameter_in_range",0,.5,1.5}})
local YTOP=0.905
L.text("F15DL_TGT_CRSR","F15DL_TGT",X+0.30*K,YTOP,0.044,L.WHITE,"LeftCenter","CRSR",nil,L.gate({{"F15DL_TGT_SRC",1.9,2.1}}))
local classes={{0,L.YELLOW,"UNKN"},{1,L.GREEN,"FRND"},{2,L.RED,"HSTL"},{3,L.CYAN,"FRND"}}
for _,cc in ipairs(classes) do
    local class,color,ident=cc[1],cc[2],cc[3]
    local node=L.node("F15DL_TGT_"..class,"F15DL_TGT",{0,0},{"F15DL_TGT_CLS"},{{"parameter_in_range",0,class-.1,class+.1}})
    L.text("F15DL_TGT_ID_"..class,node,X,YTOP,T,color,"LeftCenter",ident)
    L.value_text("F15DL_TGT_ALT_"..class,node,X,YTOP-2*STEP,T,color,"LeftCenter","%.1fK","F15DL_TGT_ALTK",{{"F15DL_TGT_ALT_OK",.5,1.5}})
    L.value_text("F15DL_TGT_GS_"..class,node,X,YTOP-3*STEP,T,color,"LeftCenter","%.0fKT","F15DL_TGT_GS",{{"F15DL_TGT_GS_OK",.5,1.5}})
    -- type name: character bank, left-aligned at X
    local bank=L.node("F15DL_TYPE_"..class,node,{0,0},L.gate({{"F15DL_TYPE_ON",.5,1.5}}))
    for slot=1,cfg.type_length do
        for k=1,#type_info.alphabet do
            local ch=type_info.alphabet:sub(k,k);local b=ch:byte()
            local p,c=L.gate({{"F15DL_TYPE_C"..slot,b-.1,b+.1}})
            L.text("F15DL_TYPE_"..class.."_"..slot.."_"..b,bank,X+(slot-0.5)*cfg.type_pitch*K,YTOP-STEP,cfg.type_size,color,"CenterCenter",ch,nil,p,c,L.PASS_ONE)
        end
    end
end

-- Ownship: cyan, as the F-15E SIT (fuselage line with wing and tail bars).
local own=L.mover("F15DL_OWN",S,nil,"F15DL_OWN_Y")
L.line("F15DL_OWN_CROSS",own,{{0,-0.050,0,0.050},{-0.042,0.012,0.042,0.012},{-0.022,-0.030,0.022,-0.030}},L.CYAN,nil,nil,{width=0.00040,boost=true})
end
