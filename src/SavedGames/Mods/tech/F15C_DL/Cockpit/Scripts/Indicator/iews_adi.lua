-- ADI page (2.0), laid out after the F-15E MPD ADI format: heading tape
-- with the steerpoint bug, CAS and altitude boxes, AOA (cockpit units, as
-- the HUD) and vertical velocity, the striped attitude ball with its pitch
-- ladder, bank scale and aircraft symbol, turn needle and slip ball.
-- Positions in display units (DU, +-1 = the IEWS glass), measured on the
-- F-15E screenshot. Values: Systems/iews_device.lua (F15IW_*).
-- Stencil: whole page level 3; the tape window and the ball raise it to 4.
return function(L,cfg)
local A="F15IW_ADI"
local WHITE,GREEN={225,230,225,255},{95,215,125,255}
local SKY,GROUND={150,140,235,255},{232,218,172,255}
local CHAR_W=L.CHAR_W
L.CHAR_W=0.25                     -- the F-15E display font is narrow
local n=0
local function name(s) n=n+1;return "F15IW_A_"..s.."_"..n end
local function W(du) return du*L.half end
local function line(parent,segs,color,width,params,controllers)
    L.line(name("L"),parent,segs,color or WHITE,params,controllers,{nohalo=true,width=W(width or 0.007)})
end
local function text(parent,x,y,size,label,align,color,params,controllers)
    L.text(name("T"),parent,x,y,size,color or WHITE,align or "CenterCenter",label,nil,params,controllers,L.PASSES_LIGHT)
end
local function value(parent,x,y,size,param,format,align,gates,color)
    L.value_text(name("V"),parent,x,y,size,color or WHITE,align or "RightCenter",format,param,gates or {},L.PASSES_LIGHT)
end
-- quads {x1,y1,x2,y2} (DU) as one mesh
local function quads(parent,list,color)
    local v,i={},{}
    for _,q in ipairs(list) do
        local k=#v
        v[k+1]={L.m(q[1]),L.m(q[2])};v[k+2]={L.m(q[3]),L.m(q[2])};v[k+3]={L.m(q[3]),L.m(q[4])};v[k+4]={L.m(q[1]),L.m(q[4])}
        for _,j in ipairs({0,1,2,0,2,3}) do i[#i+1]=k+j end
    end
    L.mesh(name("Q"),parent,v,i,color,nil,nil,true)
end
local function window(verts,indices,relation,level)
    L.stencil(name("S"),A,verts,indices,relation,level)
end
local function rect_mesh(x1,y1,x2,y2)
    return {{L.m(x1),L.m(y1)},{L.m(x2),L.m(y1)},{L.m(x2),L.m(y2)},{L.m(x1),L.m(y2)}},{0,1,2,0,2,3}
end
window({{-L.m(1),L.m(1)},{L.m(1),L.m(1)},{L.m(1),-L.m(1)},{-L.m(1),-L.m(1)}},{0,1,2,0,2,3},h_clip_relations.REWRITE_LEVEL,3)

-- ---------------------------------------------------------------- heading tape
local K=0.0359                    -- DU per degree (10 deg = 0.359 DU)
local HALF,BASE=0.62,0.747
local tv,ti=rect_mesh(-HALF-0.004,0.70,HALF+0.004,0.86)
window(tv,ti,h_clip_relations.INCREASE_IF_LEVEL,3)
L.clip=4
L.node("F15IW_A_TAPE",A,nil,{"F15IW_HDG"},{{"move_left_right_using_parameter",0,-K*L.half}})
local ticks={}
for d=-70,430,2 do ticks[#ticks+1]={d*K,BASE,d*K,BASE+0.0125} end
line("F15IW_A_TAPE",ticks,WHITE,0.006)
for d=-70,430,10 do
    if d%10==0 then text("F15IW_A_TAPE",d*K,0.794,0.069,tostring(math.floor(((d%360)/10)+0.5)%36)) end
end
L.clip=nil
window(tv,ti,h_clip_relations.DECREASE_IF_LEVEL,4)
line(A,{{-HALF,BASE,HALF,BASE}},WHITE,0.006)
-- lubber caret (green) and the steerpoint bug with its bearing
line(A,{{-0.069,0.660,0,0.724},{0,0.724,0.069,0.660}},GREEN,0.007)
L.mover("F15IW_A_STR",A,"F15IW_STR_X",nil,{{"F15IW_STR_ON",.5,1.5}})
L.mesh(name("BUG"),"F15IW_A_STR",{{0,L.m(0.728)},{L.m(-0.013),L.m(0.660)},{0,L.m(0.676)},{L.m(0.013),L.m(0.660)}},
    {0,1,2,0,2,3},WHITE,nil,nil,true)
value("F15IW_A_STR",0,0.625,0.069,"F15IW_STR_BRG","%03.0f","CenterCenter")

-- ---------------------------------------------------------------- air data
line(A,L.box(-0.7225,0.5555,0.1145,0.0415),WHITE,0.006)
value(A,-0.628,0.556,0.092,"F15IW_IAS","%.0f")
line(A,L.box(0.7755,0.5555,0.1285,0.0415),WHITE,0.006)
value(A,0.885,0.556,0.092,"F15IW_ALT","%.0f")
-- alpha symbol, then AOA in cockpit units
local ax,ay,ar=-0.828,0.471,0.019
local alpha=L.arc(ax,ay,ar,math.rad(135),math.rad(405),12)
local s45=ar*0.7071
alpha[#alpha+1]={ax+s45,ay+s45,ax+ar*2.3,ay-ar*1.05}
alpha[#alpha+1]={ax+s45,ay-s45,ax+ar*2.3,ay+ar*1.05}
line(A,alpha,WHITE,0.006)
value(A,-0.775,0.471,0.075,"F15IW_AOA","%.1f","LeftCenter")
text(A,0.559,0.471,0.075,"VV","LeftCenter")
value(A,0.885,0.471,0.075,"F15IW_VVI","%.0f")

-- ---------------------------------------------------------------- attitude ball
local RX,RY=0.612,0.556
local KP=0.0212*180/math.pi       -- DU per radian of pitch (10 deg = 0.212 DU)
local ev,ei={{0,0}},{}
for k=0,71 do local a=2*math.pi*k/72;ev[#ev+1]={L.m(RX*math.sin(a)),L.m(RY*math.cos(a))} end
for k=1,72 do ei[#ei+1]=0;ei[#ei+1]=k;ei[#ei+1]=k%72+1 end
window(ev,ei,h_clip_relations.INCREASE_IF_LEVEL,3)
L.clip=4
L.node("F15IW_A_ROLL",A,nil,{"F15IW_ROLL"},{{"rotate_using_parameter",0,1}})
L.node("F15IW_A_PITCH","F15IW_A_ROLL",nil,{"F15IW_PITCH"},{{"move_up_down_using_parameter",0,-KP*L.half}})
quads("F15IW_A_PITCH",{{-0.70,0,0.70,2.65}},{0,0,0,255})
quads("F15IW_A_PITCH",{{-0.70,-2.65,0.70,0}},{0,0,0,255})
-- horizontal stripes: lavender sky, sand ground
local PERIOD,STRIPE=0.0225,0.013
local sky,ground={},{}
for k=0,math.floor(2.65/PERIOD) do
    local y=k*PERIOD+(PERIOD-STRIPE)/2
    sky[#sky+1]={-0.70,y,0.70,y+STRIPE}
    ground[#ground+1]={-0.70,-y-STRIPE,0.70,-y}
end
quads("F15IW_A_PITCH",sky,SKY)
quads("F15IW_A_PITCH",ground,GROUND)
-- horizon, zero-pitch bow tie, 5-degree bars, "1-0" style labels
line("F15IW_A_PITCH",{{-0.70,0,0.70,0}},WHITE,0.006)
L.mesh(name("BOWTIE"),"F15IW_A_PITCH",{{L.m(-0.045),L.m(0.019)},{L.m(-0.045),L.m(-0.019)},{0,0},
    {L.m(0.045),L.m(0.019)},{L.m(0.045),L.m(-0.019)}},{0,1,2,2,3,4},WHITE,nil,nil,true)
local bars={}
for p=-85,85,5 do
    if p~=0 then
        local y=p*0.0212
        bars[#bars+1]={-0.019,y-0.0075,0.019,y+0.0075}
        if p%10==0 then
            local t=tostring(math.abs(p)/10)
            text("F15IW_A_PITCH",-0.042,y,0.075,t)
            text("F15IW_A_PITCH",0.042,y,0.075,"0")
        end
    end
end
quads("F15IW_A_PITCH",bars,WHITE)
L.clip=nil
window(ev,ei,h_clip_relations.DECREASE_IF_LEVEL,4)
-- outline, horizon reference marks, bank scale and pointer, aircraft symbol
line(A,L.polygon((function() local p={} for k=0,71 do local a=2*math.pi*k/72;p[#p+1]={RX*math.sin(a),RY*math.cos(a)} end return p end)()),WHITE,0.007)
line(A,{{-0.700,0,-0.597,0},{0.597,0,0.700,0}},WHITE,0.007)
local scale={}
for _,b in ipairs({{0,0.030},{10,0.030},{20,0.030},{30,0.070},{45,0.030},{60,0.070}}) do
    for _,sg in ipairs(b[1]==0 and {1} or {-1,1}) do
        local a=math.rad(b[1])*sg
        local x,y=RX*math.sin(a),-RY*math.cos(a)
        local d=math.sqrt(x*x+y*y)
        local ux,uy=x/d,y/d
        scale[#scale+1]={x+ux*0.008,y+uy*0.008,x+ux*(0.008+b[2]),y+uy*(0.008+b[2])}
    end
end
line(A,scale,WHITE,0.007)
L.node("F15IW_A_BANK",A,nil,{"F15IW_ROLL"},{{"rotate_using_parameter",0,1}})
line("F15IW_A_BANK",L.polygon({{-0.020,-RY+0.012},{0.020,-RY+0.012},{0,-RY-0.022}}),WHITE,0.006)
line(A,{{-0.345,0,-0.160,0},{0.160,0,0.345,0}},WHITE,0.014)
line(A,{{-0.160,0,-0.105,-0.135},{-0.105,-0.135,0,-0.028},{0,-0.028,0.105,-0.135},{0.105,-0.135,0.160,0}},WHITE,0.009)

-- ---------------------------------------------------------------- turn and slip
line(A,{{-0.300,-0.689,0.300,-0.689},{-0.300,-0.689,-0.300,-0.722},{0.300,-0.689,0.300,-0.722},
    {-0.150,-0.689,-0.150,-0.712},{0.150,-0.689,0.150,-0.712},{0,-0.689,0,-0.705}},WHITE,0.006)
L.mover("F15IW_A_TURN",A,"F15IW_TURN",nil)
line("F15IW_A_TURN",L.polygon({{0,-0.681},{0.036,-0.733},{-0.036,-0.733}}),GREEN,0.007)
line(A,L.box(0,-0.786,0.148,0.017),WHITE,0.006)
line(A,{{-0.0735,-0.769,-0.0735,-0.803},{0.0735,-0.769,0.0735,-0.803}},WHITE,0.006)
L.mover("F15IW_A_SLIP",A,"F15IW_SLIP",nil)
local ball={}
for k=0,15 do local a=2*math.pi*k/16;ball[#ball+1]={0.019*math.sin(a),-0.786+0.019*math.cos(a)} end
L.fill(name("BALL"),"F15IW_A_SLIP",ball,GREEN,nil,nil,true)

-- ---------------------------------------------------------------- legends as drawn on the F-15E page
L.text(name("INS"),A,-0.93,-0.573,L.LEGEND,WHITE,"LeftCenter","INS",nil,nil,nil,L.PASSES_LIGHT)
L.vtext(name("RCD"),A,0.93,-0.287,"RCD",L.LEGEND,WHITE)
L.text(name("M"),A,0.93,-0.573,L.LEGEND,WHITE,"CenterCenter","M",nil,nil,nil,L.PASSES_LIGHT)
L.CHAR_W=CHAR_W
end
