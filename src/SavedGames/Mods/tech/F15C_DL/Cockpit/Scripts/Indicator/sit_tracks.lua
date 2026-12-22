-- Track symbols in the F-15E SIT style. Altitude (thousands of feet) above
-- the symbol, short heading line, solid when ownship radar holds the track,
-- dotted when it is datalink-only.
--   0 unknown        yellow square (datalink-only: small flat dotted rectangle)
--   1 friendly       green circle
--   2 hostile        red triangle, apex in the direction of travel
--   3 flight member  cyan circle (larger) with its flight position number
--   4 friendly ship  blue trapezoid      5 hostile ship  red trapezoid
return function(L,cfg)
local S="F15DL_SIT"
local circle=L.circle(0,0,0.040,24)
local circle_dotted=L.dotted_circle(0,0,0.040,8)
local flight=L.circle(0,0,0.050,28)
local tri_r=0.054
local tri={}
for k=0,2 do local a=math.rad(120*k);tri[#tri+1]={tri_r*math.sin(a),tri_r*math.cos(a)} end
local triangle=L.polygon(tri)
local triangle_dotted=L.dotted_polygon(tri,2)
local square=L.box(0,0,0.038,0.038)
local flat_dotted=L.dotted_polygon({{-0.048,-0.020},{0.048,-0.020},{0.048,0.020},{-0.048,0.020}},2)
local ship=L.polygon({{-0.055,0.030},{0.055,0.030},{0.032,-0.028},{-0.032,-0.028}})
local stems={[0]={{0,0.050,0,0.095}},[1]={{0,0.040,0,0.085}},[2]={{0,tri_r,0,tri_r+0.045}},[3]={{0,0.050,0,0.095}}}
local colors={[0]=L.YELLOW,[1]=L.GREEN,[2]=L.RED,[3]=L.CYAN,[4]=L.BLUE,[5]=L.RED}
for i=1,cfg.capacity do
    local prefix="F15DL_T"..i.."_"
    local pos=L.mover(prefix.."POS",S,prefix.."X",prefix.."Y",{{prefix.."ON",.5,1.5}})
    local ori=L.node(prefix.."ORI",pos,nil,{prefix.."ROT"},{{"rotate_using_parameter",0,1}})
    local function gate(class,extra)
        local list={{prefix.."CLS",class-.1,class+.1}}
        for _,g in ipairs(extra or {}) do list[#list+1]=g end
        return L.gate(list)
    end
    local solid,dotted={prefix.."RDR",.5,1.5},{prefix.."RDR",-.5,.5}
    -- outlines
    local p,c=gate(0,{solid});L.line(prefix.."SQ",pos,square,colors[0],p,c)
    p,c=gate(0,{dotted});L.line(prefix.."SQD",pos,flat_dotted,colors[0],p,c,{nohalo=true})
    p,c=gate(1,{solid});L.line(prefix.."FR",pos,circle,colors[1],p,c)
    p,c=gate(1,{dotted});L.line(prefix.."FRD",pos,circle_dotted,colors[1],p,c,{nohalo=true})
    p,c=gate(2,{solid});L.line(prefix.."HO",ori,triangle,colors[2],p,c)
    p,c=gate(2,{dotted});L.line(prefix.."HOD",ori,triangle_dotted,colors[2],p,c,{nohalo=true})
    p,c=gate(3);L.line(prefix.."FM",pos,flight,colors[3],p,c)
    p,c=gate(4);L.line(prefix.."SF",pos,ship,colors[4],p,c)
    p,c=gate(5);L.line(prefix.."SH",pos,ship,colors[5],p,c)
    -- heading lines and altitude above (aircraft only)
    for class=0,3 do
        local datalink_square=class==0
        p,c=gate(class,{{prefix.."CV",.5,1.5}})
        L.line(prefix.."STEM"..class,ori,stems[class],colors[class],p,c,{nohalo=true})
        p,c=gate(class,{{prefix.."AV",.5,1.5}})
        c[#c+1]={"text_using_parameter",L.param(p,prefix.."ALT"),0}
        -- above the symbol, raised by half the extra text height (text scale L.TS)
        local lift=0.47*0.040*math.max(0,L.TS-1)
        L.text(prefix.."ALT"..class,pos,0,(datalink_square and 0.080 or 0.088)+lift,0.040,colors[class],"CenterCenter",nil,"%.0f",p,c,L.PASSES_LIGHT)
    end
    -- flight position number inside the flight member circle
    p,c=gate(3,{{prefix.."NUM",.5,99}})
    c[#c+1]={"text_using_parameter",L.param(p,prefix.."NUM"),0}
    -- (inside the circle: at most 1.25 x its base size whatever the text scale)
    L.text(prefix.."NUMTXT",pos,0,0,0.044*math.min(L.TS,1.25)/L.TS,colors[3],"CenterCenter",nil,"%.0f",p,c,L.PASSES_LIGHT)
end
end
