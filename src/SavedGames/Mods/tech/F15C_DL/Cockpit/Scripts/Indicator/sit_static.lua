-- SIT frame in the F-15E style: compass circle centred on the display
-- (heading-up, magnetic) with 30 degree ticks and N/E/S/W, vertical side
-- legends and the bottom legend row. Parent F15DL_SIT carries the page gate.
return function(L,cfg)
local S="F15DL_SIT"
local R=cfg.compass

-- Compass circle and rotating rose.
L.line("F15DL_COMPASS",S,L.circle(0,0,R,96),L.GREEN)
L.node("F15DL_ROSE",S,{0,0},{"F15DL_HDG"},{{"rotate_using_parameter",0,math.pi/180}})
local ticks={}
for deg=0,330,30 do
    local t=math.rad(deg)
    local outer,inner=R,R-0.035
    if deg%90==0 then outer,inner=R+0.022,R-0.05 end
    ticks[#ticks+1]={outer*math.sin(t),outer*math.cos(t),inner*math.sin(t),inner*math.cos(t)}
end
L.line("F15DL_ROSE_TICKS","F15DL_ROSE",ticks,L.GREEN)
for deg,label in pairs({[0]="N",[90]="E",[180]="S",[270]="W"}) do
    local t=math.rad(deg);local r=R-0.098
    L.text("F15DL_ROSE_"..label,"F15DL_ROSE",r*math.sin(t),r*math.cos(t),0.052,L.GREEN,"CenterCenter",label,nil,
        {"F15DL_HDG"},{{"rotate_using_parameter",0,-math.pi/180}})
end

-- Side legends (stacked letters) and their boxes.
local LX,RX,SIZE=-0.935,0.935,0.046
local function legend(name,x,y,label,gates,box_gates)
    local span=L.vtext(name,S,x,y,label,SIZE,L.WHITE,gates)
    if box_gates then
        local p,c=L.gate(box_gates)
        L.line(name.."_BOX",S,L.box(x,y,0.034,span/2+0.012),L.WHITE,p,c,{nohalo=true})
    end
end
legend("F15DL_LEG_ARMT",LX,0.56,"ARMT")
legend("F15DL_LEG_THRT",LX,0.20,"THRT",nil,{{"F15DL_THRT",.5,1.5}})
legend("F15DL_LEG_DIAG",LX,-0.16,"DIAG")
legend("F15DL_LEG_DCTR",RX,0.56,"DCTR",{{"F15DL_DCTR",.5,1.5}})
legend("F15DL_LEG_CNTR",RX,0.56,"CNTR",{{"F15DL_DCTR",-.5,.5}})
legend("F15DL_LEG_L16",RX,0.20,"L16",nil,{{"F15DL_SRC",.5,1.5}})
legend("F15DL_LEG_M",RX,-0.40,"M")

-- Bottom legend row: AIR | RDR (RDR boxed while the radar is on). The
-- F-15E's third key (TPOD) has no F-15C counterpart and is left out.
local BY=-0.965
L.text("F15DL_LEG_AIR",S,-0.62,BY,SIZE,L.WHITE,"CenterCenter","AIR",nil,nil,nil,L.PASSES_LIGHT)
L.text("F15DL_LEG_RDR",S,-0.31,BY,SIZE,L.WHITE,"CenterCenter","RDR",nil,nil,nil,L.PASSES_LIGHT)
local p,c=L.gate({{"F15DL_RADAR_ON",.5,1.5}})
L.line("F15DL_LEG_RDR_BOX",S,L.box(-0.31,BY,0.075,0.032),L.WHITE,p,c,{nohalo=true})
L.text("F15DL_LEG_SEP1",S,-0.465,BY,SIZE,L.WHITE,"CenterCenter","|",nil,nil,nil,L.PASSES_LIGHT)
end
