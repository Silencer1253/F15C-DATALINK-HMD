-- Helmet page in the Modern F-15E HMD style (its A/A screenshots: boxed
-- airspeed, altitude and headings, weapon / alpha-Mach / G block lower left,
-- range / time / bullseye block lower right, the launch zone scale with the
-- closure beside the target caret, ASE circle with an AMRAAM), monochrome
-- green. Coordinates are mrad from the line of sight (x right, y up); the HMD
-- device (id 111) computes every moving position. The data blocks blank
-- while looking through the HUD; the whole page blanks while looking down
-- into the cockpit.
--   World-fixed: contacts (hostile triangle point down, friendly circle,
--   unknown rectangle, flight member circle + number; solid = own radar,
--   dotted = datalink only; range NM left, altitude kft right, estimated
--   seconds to impact of our missile below - A once an AMRAAM is active),
--   TD box on the current target (range right, X if friendly, shoot cue and
--   time below), locator line + angle when it is outside the field of view.
dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(MILLYRADIANS)
local base=LockOn_Options.script_path
local H=dofile(base.."hmd_settings.lua")(base,base.."../../")
local L=dofile(base.."Indicator/hmd_lib.lua")
L.setup(H)
local T,LB,SM=H.text,H.label,H.small

-- The page; built twice with the optional edge (outline > 0): edge first,
-- then the symbols over it (Indicator/hmd_lib.lua).
local function build()
    -- Everything only with the HMD on and not while looking into the cockpit.
    local p,c=L.gate({{"F15HMD_ON",.5,1.5},{"F15HMD_CK",-.5,.5}})
    L.node("F15HMD_ROOT",nil,{0,0},p,c)

    -- Line of sight: small cross, or the ASE circle with an AMRAAM selected.
    -- Blanked with the data blocks while looking through the HUD.
    p,c=L.gate({{"F15HMD_CROSS",.5,1.5},{"F15HMD_BLK",.5,1.5}})
    L.line("F15HMD_CROSS","F15HMD_ROOT",{{-12,0,-4,0},{4,0,12,0},{0,4,0,12},{0,-4,0,-12}},p,c)

    -- Alpha as a small drawn symbol (the HMD font has no Greek letters).
    -- Loop open to the right, the two ends crossing into a tail (as the HUD's).
    local function alpha(name,parent,x,y,h)
        local r=h*0.32
        local seg=L.arc(x,y,r,math.rad(120),math.rad(420),12)
        local a,b=math.rad(60),math.rad(120)
        seg[#seg+1]={x+r*math.sin(a),y+r*math.cos(a),x+r*1.9,y-r*0.95}
        seg[#seg+1]={x+r*math.sin(b),y+r*math.cos(b),x+r*1.9,y+r*0.95}
        L.line(name,parent,seg,nil,nil,L.W*0.8)
    end

    -- Data blocks.
    p,c=L.gate({{"F15HMD_BLK",.5,1.5}})
    L.node("F15HMD_BLOCKS","F15HMD_ROOT",nil,p,c)
    p,c=L.gate({{"F15HMD_ASE",.5,1.5}})
    L.line("F15HMD_ASE_DASH","F15HMD_BLOCKS",L.dotted_circle(0,0,40,24),p,c)
    p,c=L.gate({{"F15HMD_ASE",1.5,2.5}})
    L.line("F15HMD_ASE_SOLID","F15HMD_BLOCKS",L.circle(0,0,40,48),p,c)
    -- Aircraft heading (top) and line-of-sight heading (bottom), boxed.
    L.line("F15HMD_HDG_BOX","F15HMD_BLOCKS",L.polygon(L.box(0,118,20,9.5)))
    L.value_text("F15HMD_HDG","F15HMD_BLOCKS",0,118,T,"CenterCenter","%03.0f","F15HMD_HDG")
    p,c=L.gate({{"F15HMD_WORLD",.5,1.5}})
    L.node("F15HMD_LOSN","F15HMD_BLOCKS",nil,p,c)
    L.line("F15HMD_LOS_BOX","F15HMD_LOSN",L.polygon(L.box(0,-118,20,9.5)))
    L.value_text("F15HMD_LOS","F15HMD_LOSN",0,-118,T,"CenterCenter","%03.0f","F15HMD_LOS")
    -- Airspeed (kt) boxed upper left, alpha below.
    L.line("F15HMD_IAS_BOX","F15HMD_BLOCKS",L.polygon(L.box(-158,72,24,10)))
    L.value_text("F15HMD_IAS","F15HMD_BLOCKS",-158,72,T,"CenterCenter","%.0f","F15HMD_IAS")
    alpha("F15HMD_AOA_SYM","F15HMD_BLOCKS",-176,50,LB)
    L.value_text("F15HMD_AOA","F15HMD_BLOCKS",-169,50,LB,"LeftCenter","%.1f","F15HMD_AOA")
    -- Altitude (ft) boxed upper right: thousands large, the rest small.
    L.line("F15HMD_ALT_BOX","F15HMD_BLOCKS",L.polygon(L.box(158,72,32,10)))
    L.value_text("F15HMD_ALTK","F15HMD_BLOCKS",161,72,T,"RightCenter","%.0f","F15HMD_ALTK",{{"F15HMD_ALTLOW",-.5,.5}})
    L.value_text("F15HMD_ALTH","F15HMD_BLOCKS",161.5,71,LB,"LeftCenter","%03.0f","F15HMD_ALTH",{{"F15HMD_ALTLOW",-.5,.5}})
    L.value_text("F15HMD_ALTS","F15HMD_BLOCKS",158,72,T,"CenterCenter","%.0f","F15HMD_ALTS",{{"F15HMD_ALTLOW",.5,1.5}})
    -- Lower left: weapon (A AIM-120, M AIM-7, S AIM-9; count; variant) and radar
    -- mode; Mach; G and the highest G so far.
    local XL,YL=-196,-34
    for _,w in ipairs({{1,"S"},{2,"M"},{3,"A"}}) do
        local params,controllers=L.gate({{"F15HMD_WSEL",w[1]-.1,w[1]+.1}})
        L.text("F15HMD_WPN_"..w[1],"F15HMD_BLOCKS",XL,YL,LB,"LeftCenter",w[2],nil,params,controllers)
    end
    L.value_text("F15HMD_WCNT","F15HMD_BLOCKS",XL+7,YL,LB,"LeftCenter","%.0f","F15HMD_WCNT",{{"F15HMD_WSEL",.5,3.5}})
    for code,letter in ipairs({"B","C","D","F","H","L","M","P","X"}) do
        local params,controllers=L.gate({{"F15HMD_WVAR",code-.1,code+.1}})
        L.text("F15HMD_WVAR_"..letter,"F15HMD_BLOCKS",XL+13,YL,LB,"LeftCenter",letter,nil,params,controllers)
    end
    for _,m in ipairs({{1,"RWS"},{2,"TWS"},{3,"STT"},{4,"VS"},{5,"BORE"},{6,"VERT"},{7,"SS"}}) do
        local params,controllers=L.gate({{"F15HMD_MODE",m[1]-.1,m[1]+.1}})
        L.text("F15HMD_MODE_"..m[2],"F15HMD_BLOCKS",XL+26,YL,LB,"LeftCenter",m[2],nil,params,controllers)
    end
    L.value_text("F15HMD_MACH","F15HMD_BLOCKS",XL+7,YL-18,LB,"LeftCenter","%.2f","F15HMD_MACH")
    L.value_text("F15HMD_G","F15HMD_BLOCKS",XL+7,YL-36,LB,"LeftCenter","%.1f","F15HMD_G")
    L.value_text("F15HMD_GMAX","F15HMD_BLOCKS",XL+30,YL-36,LB,"LeftCenter","%.1fG","F15HMD_GMAX")
    -- Lower right: target range; time (before launch: time of flight if fired
    -- now; after: to impact, flashing, and for an AMRAAM time to active);
    -- bullseye to ownship.
    local XR,YR=124,-34
    p,c=L.gate({{"F15HMD_TGT",.5,1.5}})
    L.node("F15HMD_TGTN","F15HMD_BLOCKS",nil,p,c)
    L.value_text("F15HMD_TRNG","F15HMD_TGTN",XR,YR,LB,"LeftCenter","R %.1f","F15HMD_TRNG")
    L.value_text("F15HMD_TOF_PRE","F15HMD_TGTN",XR,YR-18,LB,"LeftCenter","%.0f SEC","F15HMD_TOF",{{"F15HMD_TOFM",.5,1.5}})
    L.value_text("F15HMD_TOF_POST","F15HMD_TGTN",XR,YR-18,LB,"LeftCenter","%.0f SEC","F15HMD_TOF",{{"F15HMD_TOFM",1.5,2.5},{"F15HMD_FLASH",.5,1.5}})
    L.value_text("F15HMD_TTA","F15HMD_TGTN",XR+44,YR-18,LB,"LeftCenter","T %.0f","F15HMD_TTA",{{"F15HMD_TOFM",1.5,2.5},{"F15HMD_TTA",-.5,1e6},{"F15HMD_FLASH",.5,1.5}})
    L.text("F15HMD_TOF_NONE","F15HMD_TGTN",XR,YR-18,LB,"LeftCenter","-- SEC",nil,L.gate({{"F15HMD_TOFM",2.5,3.5},{"F15HMD_FLASH",.5,1.5}}))
    L.value_text("F15HMD_BULB","F15HMD_BLOCKS",XR,YR-36,LB,"LeftCenter","%03.0f","F15HMD_BULB",{{"F15HMD_BULV",.5,1.5}})
    L.value_text("F15HMD_BULR","F15HMD_BLOCKS",XR+17,YR-36,LB,"LeftCenter","-%.0f","F15HMD_BULR",{{"F15HMD_BULV",.5,1.5}})

    -- Missile range scale (launch zone) for the selected missile against the
    -- current target, FC3's own numbers as on the HUD. Zero range at the bottom,
    -- F15HMD_DLZ_S NM at the top (label: the radar's range setting, as on the
    -- HUD; 10 NM with an AIM-9), half of it marked on the right; right of the
    -- line ticks at RMIN (short), RPI and RAERO (longest, maximum range), each
    -- only while it is on the scale (F15HMD_DLZ_V*), and the no-escape zone
    -- RMIN..RTR as a bar; left of it the target caret with the closure (kt)
    -- beside it; SHOOT under the scale while the sight authorises a launch and
    -- the TD box is not in view (the box carries the shoot cue). Heights in mrad
    -- from the bottom (F15HMD_DLZ_Y*), before scale (head-fixed movers).
    do
        local DX,DY,DH=H.dlz_x,H.dlz_y,H.dlz_height
        local params,controllers=L.gate({{"F15HMD_DLZ_V",.5,1.5}})
        L.node("F15HMD_DLZ","F15HMD_BLOCKS",{DX,DY},params,controllers)
        L.line("F15HMD_DLZ_SCALE","F15HMD_DLZ",{{0,0,0,DH},{0,DH,4,DH},{0,DH/2,4,DH/2},{0,0,4,0}})
        L.value_text("F15HMD_DLZ_S","F15HMD_DLZ",0,DH+7,SM,"CenterCenter","%.0f","F15HMD_DLZ_S")
        L.value_text("F15HMD_DLZ_M","F15HMD_DLZ",6,DH/2+5,SM,"LeftCenter","%.0f","F15HMD_DLZ_MID")
        for _,t in ipairs({{"MIN",{{0,0,5,0}}},{"PI",{{0,0,8,0}}},{"MAX",{{0,0,12,0},{12,0,12,-4}}}}) do
            L.mover("F15HMD_DLZ_"..t[1],"F15HMD_DLZ","F15HMD_DLZ_X0","F15HMD_DLZ_Y"..t[1],{{"F15HMD_DLZ_V"..t[1],.5,1.5}},true)
            L.line("F15HMD_DLZ_"..t[1].."_TICK","F15HMD_DLZ_"..t[1],t[2])
        end
        -- No-escape bar: 34 pieces, each shown while RMIN..RTR covers it.
        local n=34;local h=DH/n
        for i=0,n-1 do
            local y0,y1=i*h,(i+1)*h
            local p2,c2=L.gate({{"F15HMD_DLZ_YMIN",-1,y0+0.01},{"F15HMD_DLZ_YTR",y1-0.01,1e6}})
            L.mesh("F15HMD_DLZ_NEZ"..i,"F15HMD_DLZ",{{2,y0},{5,y0},{5,y1},{2,y1}},{0,1,2,0,2,3},L.C,p2,c2)
        end
        L.mover("F15HMD_DLZ_TGT","F15HMD_DLZ","F15HMD_DLZ_X0","F15HMD_DLZ_YTGT",nil,true)
        L.line("F15HMD_DLZ_CARET","F15HMD_DLZ_TGT",{{-11,5,-2,0},{-2,0,-11,-5}})
        L.value_text("F15HMD_DLZ_VC","F15HMD_DLZ_TGT",-13,0,SM,"RightCenter","%.0f","F15HMD_VC")
        local p3,c3=L.gate({{"F15HMD_DLZ_SHOOT",.5,1.5},{"F15HMD_TD_V",-.5,.5}})
        L.text("F15HMD_DLZ_SHOOT","F15HMD_DLZ",0,-10,LB,"CenterCenter","SHOOT",nil,p3,c3)
    end

    -- Short notes after a key press (about 2 s).
    L.value_text("F15HMD_NOTE_RNG","F15HMD_ROOT",0,-142,LB,"CenterCenter","HMD RNG %.0f","F15HMD_NOTEV",{{"F15HMD_NOTE",.9,1.1}})
    L.value_text("F15HMD_NOTE_DCLT","F15HMD_ROOT",0,-142,LB,"CenterCenter","DCLT %.0f","F15HMD_NOTEV",{{"F15HMD_NOTE",1.9,2.1}})

    -- World-fixed symbols: only with a valid view pose.
    p,c=L.gate({{"F15HMD_WORLD",.5,1.5}})
    L.node("F15HMD_WORLDN","F15HMD_ROOT",nil,p,c)
    local tri={{-10,6},{10,6},{0,-10}}
    local rect=L.box(0,0,11,6.5)
    local shapes={
        {L.polygon(tri),L.dotted_polygon(tri,3)},               -- 1 hostile
        {L.circle(0,0,8.5,20),L.dotted_circle(0,0,8.5,8)},      -- 2 friendly
        {L.polygon(rect),L.dotted_polygon(rect,3)},             -- 3 unknown
        {L.circle(0,0,8.5,20),L.dotted_circle(0,0,8.5,8)},      -- 4 flight member
    }
    for i=1,H.contact_slots do
        local s="F15HMD_C"..i.."_"
        local name="F15HMD_C"..i
        L.mover(name,"F15HMD_WORLDN",s.."X",s.."Y",{{s.."S",.5,4.5}})
        for k=1,4 do
            for d=0,1 do
                local params,controllers=L.gate({{s.."S",k-.1,k+.1},{s.."D",d-.1,d+.1}})
                L.line(name.."_K"..k.."D"..d,name,shapes[k][d+1],params,controllers)
            end
        end
        L.value_text(name.."_R",name,-16,0,LB,"RightCenter","%.0f",s.."R")
        L.value_text(name.."_A",name,16,0,LB,"LeftCenter","%.0f",s.."A")
        L.value_text(name.."_N",name,0,19,LB,"CenterCenter","%.0f",s.."N",{{s.."S",3.9,4.1}})
        -- Estimated seconds to impact of our missile; A once an AMRAAM is active.
        L.value_text(name.."_T",name,0,-17,SM,"CenterCenter","%.0f",s.."T",{{s.."T",-.5,1e6},{s.."TA",-.5,.5}})
        L.value_text(name.."_TA",name,0,-17,SM,"CenterCenter","A%.0f",s.."T",{{s.."T",-.5,1e6},{s.."TA",.5,1.5}})
        L.text(name.."_TN",name,0,-17,SM,"CenterCenter","--",nil,L.gate({{s.."T",-2.5,-1.5}}))
    end
    -- Locked target.
    L.mover("F15HMD_TD","F15HMD_WORLDN","F15HMD_TD_X","F15HMD_TD_Y",{{"F15HMD_TD_V",.5,1.5}})
    L.line("F15HMD_TD_BOX","F15HMD_TD",L.polygon(L.box(0,0,13,13)))
    L.value_text("F15HMD_TD_RNG","F15HMD_TD",19,0,LB,"LeftCenter","%.1f","F15HMD_TD_R")
    p,c=L.gate({{"F15HMD_TD_F",.5,1.5}})
    L.line("F15HMD_TD_FRIEND","F15HMD_TD",{{-13,-13,13,13},{-13,13,13,-13}},p,c)
    -- Below the box: time to impact of our missile, and the shoot cue (a star).
    L.value_text("F15HMD_TD_T","F15HMD_TD",0,-21,SM,"CenterCenter","%.0f","F15HMD_TD_T",{{"F15HMD_TD_T",-.5,1e6},{"F15HMD_TD_TA",-.5,.5}})
    L.value_text("F15HMD_TD_TA","F15HMD_TD",0,-21,SM,"CenterCenter","A%.0f","F15HMD_TD_T",{{"F15HMD_TD_T",-.5,1e6},{"F15HMD_TD_TA",.5,1.5}})
    L.text("F15HMD_TD_TN","F15HMD_TD",0,-21,SM,"CenterCenter","--",nil,L.gate({{"F15HMD_TD_T",-2.5,-1.5}}))
    do
        local pts={}
        for k=0,9 do
            local r=(k%2==0) and 6 or 2.6
            local a=math.pi*k/5
            pts[#pts+1]={r*math.sin(a),-33+r*math.cos(a)}
        end
        p,c=L.gate({{"F15HMD_TD_SH",.5,1.5}})
        L.line("F15HMD_TD_SHOOT","F15HMD_TD",L.polygon(pts),p,c)
    end
    -- Locator line toward a locked target outside the field of view, inside the
    -- data blocks; the angle off the line of sight shows under the cross.
    L.rotor("F15HMD_LOC","F15HMD_WORLDN","F15HMD_LOC_ROT",{{"F15HMD_LOC_V",.5,1.5}})
    L.line("F15HMD_LOC_LINE","F15HMD_LOC",{{0,24,0,96},{-6,86,0,96},{6,86,0,96}})
    L.value_text("F15HMD_LOC_DEG","F15HMD_WORLDN",0,-30,LB,"CenterCenter","%.0f","F15HMD_LOC_DEG",{{"F15HMD_LOC_V",.5,1.5}})

    -- DIAG page: nose-line diamond and the raw values behind the display.
    p,c=L.gate({{"F15HMD_DIAG",.5,1.5}})
    L.node("F15HMD_DIAGN","F15HMD_ROOT",nil,p,c)
    L.mover("F15HMD_BS","F15HMD_DIAGN","F15HMD_BS_X","F15HMD_BS_Y",{{"F15HMD_BS_V",.5,1.5},{"F15HMD_WORLD",.5,1.5}})
    L.line("F15HMD_BS_MARK","F15HMD_BS",L.polygon({{0,7},{7,0},{0,-7},{-7,0}}))
    local X0,Y0,DY=-300,196,15
    L.text("F15HMD_D_TITLE","F15HMD_DIAGN",X0,Y0,SM,"LeftCenter","F15DL HMD DIAG "..H.version)
    local rows={
        {{"POSE %.0f","POSE",0},{"AGE %.0f","AGE",60},{"HZ %.0f","RATE",120}},
        {{"HEAD %.1f","HY",0},{"%.1f","HP",72}},
        {{"SVC %.0f","SVC",0},{"%.1f","SY",50},{"%.1f","SP",100}},
        {{"SIGN %.0f","SIGN",0},{"SRC %.0f","SRC",60}},
        {{"ROWS %.0f","ROWS",0},{"VIS %.0f","VIS",60}},
        {{"READ %.0f","READ",0},{"W %.0f","WM",60},{"MISS %.0f","MISS",100}},
        {{"DLZ %.1f","DZA",0},{"%.1f","DZP",64},{"%.1f","DZT",106},{"%.1f","DZM",148}},
        {{"SCALE %.0f","DZS",0},{"SRC %.0f","DZW",72}},
    }
    for r,row in ipairs(rows) do
        for _,cell in ipairs(row) do
            L.value_text("F15HMD_D_"..cell[2],"F15HMD_DIAGN",X0+cell[3],Y0-r*DY,SM,"LeftCenter",cell[1],"F15HMD_D_"..cell[2])
        end
    end
end
if L.outlined() then L.pass("outline");build() end
L.pass("main");build()
if log and log.write then
    log.write("F15DL",log.INFO,string.format("HMD page v%s built: %d elements, %d contact slots, scale %g, size x%.2f, colour %d,%d,%d lines %d text %d, %s, edge %.1f, bold %.2f",
        H.version,L.count,H.contact_slots,L.S,L.K,H.color[1],H.color[2],H.color[3],H.color[4],H.text_color[4],
        H.blend==1 and "additive" or "half-transparent",L.OW,L.BOLD))
end
