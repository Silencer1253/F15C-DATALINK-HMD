-- RWR page as the F-15E TEWS format: compass rose (36 places every 10
-- degrees, N 3 6 E ... 33 at the 30 degree places, ticks between) turning
-- with magnetic heading, nose up, ownship mark in the centre, the four edge
-- triangles. Emitters (16 slots, placed by the device:
-- Systems/iews_device.lua) show their 2-character symbol:
--   white symbols; lock / track: yellow ring, missile guidance: red ring,
--   symbol and ring flashing
--   hat above: airborne emitter      diamond: highest priority
-- Top right: chaff / flare counts. Top left: ECM status (ECM ON green, ECM
-- OFF white, ECM FAIL amber; nothing while FC3 does not report it), LAUNCH
-- flashing below it on a missile guidance signal; NO DATA when the RWR
-- picture is not exported.
return function(L,cfg)
local R="F15IW_RWR"
local CY,RO=0.03,0.78
local W={235,235,235,255}
local scope=L.node("F15IW_SCOPE",R,{0,CY})
local rose=L.node("F15IW_ROSE",scope,{0,0},{"F15IW_HDG"},{{"rotate_using_parameter",0,math.pi/180}})
local labels={[0]="N",[3]="3",[6]="6",[9]="E",[12]="12",[15]="15",[18]="S",[21]="21",[24]="24",[27]="W",[30]="30",[33]="33"}
local ticks={}
for i=0,35 do
    local t=math.rad(i*10)
    if labels[i] then
        L.text("F15IW_ROSE_"..i,rose,RO*math.sin(t),RO*math.cos(t),0.060,W,"CenterCenter",labels[i],nil,
            {"F15IW_HDG"},{{"rotate_using_parameter",0,-math.pi/180}},L.PASSES_LIGHT)
    else
        local a,b=RO-0.022,RO+0.022
        ticks[#ticks+1]={a*math.sin(t),a*math.cos(t),b*math.sin(t),b*math.cos(t)}
    end
end
L.line("F15IW_ROSE_TICKS",rose,ticks,W,nil,nil,{nohalo=true,width=0.00034})
-- ownship mark and the edge triangles (as the F-15E TEWS)
L.line("F15IW_OWN",scope,{{0,0.010,0,0.050},{-0.022,-0.020,0.022,-0.020}},W,nil,nil,{nohalo=true,width=0.00034})
for i,t in ipairs({{0,0.92,0,-1},{0,-0.86,0,1},{-0.92,CY,1,0},{0.92,CY,-1,0}}) do
    local x,y,dx,dy=t[1],t[2],t[3],t[4]
    local s=0.045
    L.fill("F15IW_TRI"..i,R,{{x+dx*s*1.2,y+dy*s*1.2},{x-dy*s,y-dx*s},{x+dy*s,y+dx*s}},W)
end
-- emitters: white 2-character symbol from two character codes (C1, C2;
-- character banks, never a string parameter), centred by DX; flashing (VIS)
-- while guiding a missile. Modifiers: hat above = airborne (white / yellow
-- lock / red guidance), yellow circle = lock / track, red circle = missile
-- guidance, white diamond = highest priority.
local SIZE,PITCH=0.085,0.050
local ALPHA="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
local hat={{-0.050,0.058,0,0.092},{0,0.092,0.050,0.058}}
local colors={{0,W},{1,L.YELLOW},{2,L.RED}}
for i=1,16 do
    local n="F15IW_W"..i.."_"
    local node=L.mover("F15IW_W"..i,scope,n.."X",n.."Y",{{n.."ON",.5,1.5}})
    local vis=L.node("F15IW_W"..i.."_V",node,{0,0},L.gate({{n.."VIS",.5,1.5}}))
    local bank=L.mover("F15IW_W"..i.."_B",vis,n.."DX",nil)
    for slot,param in ipairs({n.."C1",n.."C2"}) do
        for k=1,#ALPHA do
            local ch=ALPHA:sub(k,k);local b=ch:byte()
            local p,c=L.gate({{param,b-.1,b+.1}})
            L.text("F15IW_W"..i.."_C"..slot.."_"..b,bank,(slot-1)*PITCH,0,SIZE,W,"CenterCenter",ch,nil,p,c,L.PASS_ONE)
        end
    end
    for _,cc in ipairs(colors) do
        local sig,color=cc[1],cc[2]
        local p,c=L.gate({{n.."SIG",sig-.1,sig+.1},{n.."AIR",.5,1.5}})
        L.line("F15IW_W"..i.."_HAT"..sig,vis,hat,color,p,c,{nohalo=true,width=0.00030})
        if sig>0 then
            local q,d=L.gate({{n.."SIG",sig-.1,sig+.1}})
            L.line("F15IW_W"..i.."_RING"..sig,vis,L.circle(0,0,0.078,32),color,q,d,{nohalo=true,width=0.00030})
        end
    end
    local p,c=L.gate({{n.."PRI",.5,1.5}})
    L.line("F15IW_W"..i.."_PRI",node,L.polygon({{0,0.112},{0.118,0},{0,-0.112},{-0.118,0}}),L.WHITE,p,c,{nohalo=true,width=0.00030})
end
-- countermeasures (set by the PACS device from the SIT status)
L.value_text("F15IW_CHF",R,0.95,0.905,0.062,L.WHITE,"RightCenter","CHF %.0f","F15DL_CHF",{{"F15DL_CHF_OK",.5,1.5}},L.PASSES_LIGHT)
L.value_text("F15IW_FLR",R,0.95,0.820,0.062,L.WHITE,"RightCenter","FLR %.0f","F15DL_FLR",{{"F15DL_FLR_OK",.5,1.5}},L.PASSES_LIGHT)
-- ECM (F15IW_ECM: 0 off, 1 on, 2 failed, -1 not shown), in line with CHF
for _,e in ipairs({{0,"ECM OFF",L.WHITE},{1,"ECM ON",L.GREEN},{2,"ECM FAIL",L.AMBER}}) do
    local p,c=L.gate({{"F15IW_ECM",e[1]-.1,e[1]+.1}})
    L.text("F15IW_ECM_"..e[1],R,-0.95,0.905,0.062,e[3],"LeftCenter",e[2],nil,p,c,L.PASSES_LIGHT)
end
local p,c=L.gate({{"F15IW_LAUNCH",.5,1.5},{"F15IW_BLINK",.5,1.5}})
L.text("F15IW_LAUNCH",R,-0.95,0.815,0.070,L.RED,"LeftCenter","LAUNCH",nil,p,c)
p,c=L.gate({{"F15IW_RWR_OK",-.5,.5}})
L.text("F15IW_NODATA",R,0,CY-0.22,0.062,L.AMBER,"CenterCenter","NO DATA",nil,p,c)
end
