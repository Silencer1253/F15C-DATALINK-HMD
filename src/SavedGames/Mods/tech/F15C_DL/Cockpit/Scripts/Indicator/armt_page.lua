-- ARMT format (2.0): a 1:1 copy of the FC3 F-15C MPCD weapon page as the
-- DCS F-15C Flight Manual draws it (Figure 23, "MPCD"). Every place and size
-- below is a pixel coordinate of that figure, mapped onto this screen:
--   * the figure's glass (x 302-569, y 68-334 px, centre 435.5, 201) on the
--     glass seen in the cockpit (about +-1.07 DU high in the user's
--     screenshot): 0.00807 DU per pixel, glass centre on DU 0,0;
--   * text 0.100 DU high: the figure's capitals are 9 px (a STBY of 31 px,
--     a 120C of 27 px; in-game words measure 2.49 / 2.18 x the text height);
--   * the outline and the boxes are dotted as in the figure: 1 px dots on a
--     2 px pitch; the planform outline in cyan (0, 235, 255), the line colour
--     of the weapons page in F15 DL 1.2 (user request 2026-12-22; white in
--     the figure), the boxes white;
--   * legends of push buttons keep the figure's distance from the glass edge
--     but sit level with / centred on this cockpit's buttons (its buttons
--     are closer together than the figure's).
-- Content, as the manual describes it:
--   top row     PYLON / FUEL under L, C, R: a tank on the left wing, centre
--               line or right wing pylon (FUEL) or none (PYLON)
--   left        rounds (counted in tens, as the manual says) and the fixed
--               gun legends; NML, A/G, SCAN by their buttons
--   right       CHF / FLR, CMD MSS, GLOBAL; COOL (boxed) while an AIM-9 is
--               aboard; MENU
--   centre      the eight missile stations on a dotted planform: status line
--               (RDY boxed = selected; STBY = same class as the selected one;
--               SRM / MRM = the other class) over the missile (7M, 120C ...)
--   bottom      MODE, S, SIT (PB 10 opens the SIT format)
-- Station places: the export lists the stations in FC3's order, pairs from
-- both ends of the mission-editor numbering (seen in the 2.0 flights: wing
-- tanks at 3 / 4, AIM-9 at 5 / 6, an empty 11 = the centre line):
--   1 / 2  ME 1 / 11  wing outboard rails      left / right
--   3 / 4  ME 2 / 10  wing pylons (tanks)      top row L / R
--   5 / 6  ME 3 / 9   wing inboard rails       left / right
--   7      ME 4       left aft fuselage        8  ME 8  right forward fuselage
--   9      ME 5       left forward fuselage   10  ME 7  right aft fuselage
--   11     ME 6       centre line (tank)       top row C
-- (fore / aft from the Pylon4/5/7/8 connectors of Bazar/World/Shapes/F-15.EDM;
-- the export logs what each index holds: "stores by export index").
-- Data: section A of the export file (Systems/stores_layer.lua) and the SIT
-- status (chaff, flares).
return function(L,cfg)
local A="F15DL_ARMT"
local ts,ts_side=L.TS,L.TS_SIDE
L.TS,L.TS_SIDE=1,1 -- the figure's sizes, not the pacs_text scale
local S=0.00807
local function X(px) return (px-435.5)*S end
local function Y(py) return (201-py)*S end
local T=0.100
local W=L.WHITE
local CYAN={0,235,255,255} -- planform: the F15 DL 1.2 weapons-page line colour
local PB=cfg.pb
local LIGHT=L.PASSES_LIGHT
local function text(name,x,y,label,align,gates)
    local p,c=L.gate(gates)
    L.text(name,A,x,y,T,W,align,label,nil,p,c,LIGHT)
end
local function value(name,x,y,format,param,align,gates)
    L.value_text(name,A,x,y,T,W,align,format,param,gates,LIGHT)
end
-- dotted polyline (DU points): square dots one figure pixel wide, two apart
local DOT=L.m(S)
local function dotted(points)
    local s={}
    local t=0
    for i=1,#points-1 do
        local a,b=points[i],points[i+1]
        local dx,dy=b[1]-a[1],b[2]-a[2]
        local d=math.sqrt(dx*dx+dy*dy)
        while t<=d do
            local x,y=a[1]+dx*t/d,a[2]+dy*t/d
            s[#s+1]={x,y,x+dx/d*1e-5,y+dy/d*1e-5}
            t=t+2*S
        end
        t=t-d
    end
    return s
end
local function dotted_box(name,cx,cy,hw,hh,gates)
    local p,c=L.gate(gates)
    L.line(name,A,dotted({{cx-hw,cy+hh},{cx+hw,cy+hh},{cx+hw,cy-hh},{cx-hw,cy-hh},{cx-hw,cy+hh}}),W,p,c,{nohalo=true,width=DOT})
end
local function px_points(list)
    local out={}
    for i,p in ipairs(list) do out[i]={X(p[1]),Y(p[2])} end
    return out
end
local OK={"F15DL_ARM_OK",.5,1.5}

-- planform: open at the nose, broken under the aft status line
local outline={}
for _,side in ipairs({
    {{398,125},{328,248.5},{353,286},{367,280},{397,280}},
    {{471,125},{541,248.5},{516,286},{502,280},{472,280}}}) do
    for _,s in ipairs(dotted(px_points(side))) do outline[#outline+1]=s end
end
L.line("F15DL_ARMT_OUTLINE",A,outline,CYAN,nil,nil,{nohalo=true,width=DOT})

-- missile stations
local labels={[1]="9M",[2]="9P",[3]="9X",[4]="9L",[5]="7M",[6]="7F",[7]="7MH",[8]="120B",[9]="120C",[11]="7P",[12]="9",[99]="?"}
local codes={}
for code,_ in pairs(labels) do codes[#codes+1]=code end
table.sort(codes)
local status={{1,"STBY"},{2,"RDY"},{3,"SRM"},{4,"MRM"},{5,"FUEL"}}
local FWD,AFT,WING={119.5,135},{271.5,287},{203.5,217} -- status, missile line (px)
local C,R,Lft="CenterCenter","RightCenter","LeftCenter"
local slots={
    [1]={WING,380.25,C},[2]={WING,486.5,C},
    [5]={WING,430,R},[6]={WING,439,Lft},
    [7]={AFT,432,R},[8]={FWD,437,Lft},
    [9]={FWD,432,R},[10]={AFT,437,Lft},
}
for i=1,10 do
    local slot=slots[i]
    if slot then
        local row,x,align=slot[1],slot[2],slot[3]
        local prefix="F15DL_A"..i.."_"
        for _,st in ipairs(status) do
            text(prefix.."S"..st[1],X(x),Y(row[1]),st[2],align,{OK,{prefix.."ST",st[1]-.1,st[1]+.1}})
        end
        for _,code in ipairs(codes) do
            text(prefix.."T"..code,X(x),Y(row[2]),labels[code],align,{OK,{prefix.."CODE",code-.1,code+.1}})
        end
        value(prefix.."N",X(x),Y(row[2]),"%.0f",prefix.."N",align,{OK,{prefix.."ST",4.9,5.1}})
        -- RDY: both lines boxed (figure: 3.6 px over the status capitals, at
        -- the foot of the missile line, 37.5 px wide)
        local bx=x+(align==R and -13.5 or (align==Lft and 13.5 or 0))
        local top,bottom=row[1]-8.1,row[2]+4.9
        dotted_box(prefix.."RDY_BOX",X(bx),Y((top+bottom)/2),18.75*S,(bottom-top)/2*S,{OK,{prefix.."ST",1.9,2.1}})
    end
end

-- top row: what hangs under L (left wing pylon), C (centre line), R
for _,t in ipairs({{3,20},{11,18},{4,16}}) do
    local prefix="F15DL_A"..t[1].."_"
    local x=PB[t[2]][1]
    text("F15DL_ARMT_FUEL"..t[1],x,Y(83),"FUEL",C,{OK,{prefix.."ST",4.9,5.1}})
    text("F15DL_ARMT_PYLON"..t[1],x,Y(83),"PYLON",C,{OK,{prefix.."ST",-.1,4.9}})
end

-- gun (rounds in tens), boxed while the gun is selected
value("F15DL_ARMT_GUN",X(309),Y(99),"%.0fP B3 DGR FWD","F15DL_ARM_GUN10",Lft,{OK,{"F15DL_ARM_GUN10",-.5,99999}})
dotted_box("F15DL_ARMT_GUN_BOX",X(322),Y(99),16.5*S,8.25*S,{OK,{"F15DL_ARM_GUN_SEL",.5,1.5}})
text("F15DL_ARMT_GUN2",X(310),Y(115),"HIGH B2 MAN",Lft)
text("F15DL_ARMT_GUN3",X(328),Y(130),"B1 AUT",Lft)

-- countermeasures and dispenser program
value("F15DL_ARMT_CHF",X(561.5),Y(99),"CHF %.0f","F15DL_CHF",R,{{"F15DL_CHF_OK",.5,1.5}})
value("F15DL_ARMT_FLR",X(562),Y(115),"FLR %.0f","F15DL_FLR",R,{{"F15DL_FLR_OK",.5,1.5}})
text("F15DL_ARMT_CMD",X(562),Y(130),"CMD MSS",R)
text("F15DL_ARMT_GLOBAL",X(562),Y(145.5),"GLOBAL",R)

-- push-button legends
text("F15DL_ARMT_NML",X(309),PB[2][2],"NML",Lft)
text("F15DL_ARMT_AG",X(309),PB[3][2],"A/G",Lft)
text("F15DL_ARMT_SCAN",X(309),PB[5][2],"SCAN",Lft)
local cool={OK,{"F15DL_ARM_T9",.5,99}}
text("F15DL_ARMT_COOL",X(562),PB[13][2],"COOL",R,cool)
dotted_box("F15DL_ARMT_COOL_BOX",X(546.5),PB[13][2],18.5*S,8.25*S,cool)
text("F15DL_ARMT_MENU",X(562),PB[11][2],"MENU",R)
text("F15DL_ARMT_MODE",PB[6][1],Y(322.5),"MODE",C)
text("F15DL_ARMT_S",PB[7][1],Y(322.5),"S",C)
text("F15DL_ARMT_SIT",PB[10][1],Y(322.5),"SIT",C)

-- no stores export (e.g. a server that keeps own-aircraft data back)
local q,d=L.gate({{"F15DL_ARM_OK",-.5,.5}})
L.text("F15DL_ARMT_NODATA",A,0,Y(240),0.080,L.AMBER,"CenterCenter","NO STORES DATA",nil,q,d)
L.TS,L.TS_SIDE=ts,ts_side
end
