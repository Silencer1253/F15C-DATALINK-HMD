-- Element helpers for the MPCD overlay. Coordinates passed in are display
-- units (DU): screen centre 0,0, half of the smaller screen side = 1.0.
-- Only element types, properties and controllers already proven in the
-- MiG-29S SA overlay are used here. Fixed in-plane rotations are applied with
-- rotate_using_parameter on the constant parameter F15DL_ONE, so they follow
-- the same (verified) sign convention as the rotating compass.
local L={}
local materials,fonts={},{}
local function key(c) return c[1]..','..c[2]..','..c[3]..','..c[4] end
function L.mat(c) local k=key(c);if not materials[k] then materials[k]=MakeMaterial(nil,c) end;return materials[k] end
function L.font(c) local k=key(c);if not fonts[k] then fonts[k]=MakeFont({used_DXUnicodeFontData='font_arial_17'},c) end;return fonts[k] end
function L.setup(geo)
    L.width,L.height=geo.width,geo.height
    L.half=math.min(geo.width,geo.height)/2
end
function L.m(v) return v*L.half end
L.W=0.00034          -- main stroke width, metres
L.HALO=0.00080       -- glow stroke width, metres
L.count=0

-- F-15E SIT palette (RGBA).
L.BG={5,12,8,255}
L.GREEN={95,215,125,255}     -- compass, scan limits, range, friendly
L.WHITE={225,230,225,255}    -- legends, ownship, route, readouts
L.CYAN={70,215,235,255}      -- flight members, lock line, bullseye->ownship
L.RED={240,70,70,255}        -- hostile
L.YELLOW={235,215,60,255}    -- unknown
L.AMBER={240,165,40,255}     -- SAM rings, bullseye->target
L.MAGENTA={235,60,235,255}   -- ownship inside a SAM ring
L.GRAY={135,140,135,255}     -- SAM radar off
L.BLUE={80,140,255,255}      -- friendly ship
function L.alpha(c,a) return {c[1],c[2],c[3],a} end

-- Gate list {{param,lo,hi},...} -> element_params, controllers.
function L.gate(list)
    local params,controllers={},{}
    for i,g in ipairs(list or {}) do params[i]=g[1];controllers[i]={'parameter_in_range',i-1,g[2],g[3]} end
    return params,controllers
end
-- Append a parameter and return its zero-based index.
function L.param(params,name) params[#params+1]=name;return #params-1 end

-- Stencil (2.0): while L.clip holds a level, new elements are drawn only
-- where the stencil has that level (see L.stencil).
L.clip=nil
local function base(e,name,parent,pos,params,controllers)
    e.name=name;e.parent_element=parent;e.collimated=false
    if pos then e.init_pos=pos end
    if params and #params>0 then e.element_params=params;e.controllers=controllers end
    L.count=L.count+1
end
local function clip(e)
    if L.clip then e.h_clip_relation=h_clip_relations.COMPARE;e.level=L.clip
    else e.h_clip_relation=h_clip_relations.NULL end
end
-- Invisible mesh that writes the stencil: relation REWRITE_LEVEL (set the
-- level), INCREASE_IF_LEVEL / DECREASE_IF_LEVEL (step it where it equals level).
function L.stencil(name,parent,verts,indices,relation,level,params,controllers,pos_du)
    local e=CreateElement 'ceMeshPoly'
    base(e,name,parent,pos_du and {L.m(pos_du[1]),L.m(pos_du[2]),0} or nil,params,controllers)
    e.primitivetype='triangles';e.vertices=verts;e.indices=indices;e.material=L.mat({255,255,255,255})
    e.blend_mode=blend_mode.IBM_NO_WRITECOLOR;e.change_opacity=false
    e.h_clip_relation=relation;e.level=level
    Add(e)
end
function L.node(name,parent,pos_du,params,controllers)
    local e=CreateElement 'ceSimple'
    base(e,name,parent,pos_du and {L.m(pos_du[1]),L.m(pos_du[2]),0} or nil,params,controllers)
    Add(e)
    return name
end
-- Node moved by two DU parameters (plus optional gates).
function L.mover(name,parent,xparam,yparam,gates)
    local params,controllers=L.gate(gates)
    if xparam then controllers[#controllers+1]={'move_left_right_using_parameter',L.param(params,xparam),L.half} end
    if yparam then controllers[#controllers+1]={'move_up_down_using_parameter',L.param(params,yparam),L.half} end
    return L.node(name,parent,{0,0},params,controllers)
end
-- Node with a fixed in-plane rotation (radians, counter-clockwise positive).
function L.turn(name,parent,angle,gates)
    local params,controllers=L.gate(gates)
    controllers[#controllers+1]={'rotate_using_parameter',L.param(params,'F15DL_ONE'),angle}
    return L.node(name,parent,nil,params,controllers)
end
function L.mesh(name,parent,verts,indices,color,params,controllers,opaque)
    local e=CreateElement 'ceMeshPoly'
    base(e,name,parent,nil,params,controllers)
    e.primitivetype='triangles';e.vertices=verts;e.indices=indices;e.material=L.mat(color)
    e.additive_alpha=not opaque;clip(e)
    Add(e)
end
-- Segments {x1,y1,x2,y2} in DU -> quads of the given width (metres).
function L.stroke(segments,width)
    local verts,indices={},{}
    for _,s in ipairs(segments) do
        local x1,y1,x2,y2=L.m(s[1]),L.m(s[2]),L.m(s[3]),L.m(s[4])
        local dx,dy=x2-x1,y2-y1;local len=math.sqrt(dx*dx+dy*dy)
        if len>1e-9 then
            local ux,uy=dx/len*width/2,dy/len*width/2
            local nx,ny=-uy,ux
            local n=#verts
            verts[n+1]={x1-ux+nx,y1-uy+ny};verts[n+2]={x2+ux+nx,y2+uy+ny}
            verts[n+3]={x2+ux-nx,y2+uy-ny};verts[n+4]={x1-ux-nx,y1-uy-ny}
            for _,j in ipairs({0,1,2,0,2,3}) do indices[#indices+1]=n+j end
        end
    end
    return verts,indices
end
-- Line set: optional halo pass + main pass (+ optional boost pass).
function L.line(name,parent,segments,color,params,controllers,opt)
    opt=opt or {}
    local width=opt.width or L.W
    if not opt.nohalo then
        local hv,hi=L.stroke(segments,opt.halo or math.max(L.HALO,width*2.4))
        L.mesh(name..'_H',parent,hv,hi,L.alpha(color,opt.halo_alpha or 60),params,controllers)
    end
    local v,i=L.stroke(segments,width)
    L.mesh(name,parent,v,i,color,params,controllers)
    if opt.boost then L.mesh(name..'_B',parent,v,i,color,params,controllers) end
end
-- Filled convex polygon (DU points).
function L.fill(name,parent,points,color,params,controllers,opaque)
    local verts,indices={},{}
    for i,p in ipairs(points) do verts[i]={L.m(p[1]),L.m(p[2])} end
    for i=2,#points-1 do indices[#indices+1]=0;indices[#indices+1]=i-1;indices[#indices+1]=i end
    L.mesh(name,parent,verts,indices,color,params,controllers,opaque)
end
-- Shape generators (DU). Angles are clockwise from up.
function L.arc(cx,cy,r,from,to,n)
    local s={}
    for i=0,n-1 do
        local a,b=from+(to-from)*i/n,from+(to-from)*(i+1)/n
        s[#s+1]={cx+r*math.sin(a),cy+r*math.cos(a),cx+r*math.sin(b),cy+r*math.cos(b)}
    end
    return s
end
function L.circle(cx,cy,r,n) return L.arc(cx,cy,r,0,2*math.pi,n or 48) end
function L.dotted_circle(cx,cy,r,dashes)
    local s={}
    for i=0,dashes-1 do
        local a=2*math.pi*i/dashes
        for _,seg in ipairs(L.arc(cx,cy,r,a,a+math.pi/dashes,3)) do s[#s+1]=seg end
    end
    return s
end
-- Filled disc as triangles (metres), for stencil masks.
function L.disc(r_du,n)
    local verts,indices={{0,0}},{}
    for i=0,n-1 do local a=2*math.pi*i/n;verts[#verts+1]={L.m(r_du*math.sin(a)),L.m(r_du*math.cos(a))} end
    for i=1,n do indices[#indices+1]=0;indices[#indices+1]=i;indices[#indices+1]=i%n+1 end
    return verts,indices
end
function L.polygon(points)
    local s={}
    for i=1,#points do local a,b=points[i],points[i%#points+1];s[#s+1]={a[1],a[2],b[1],b[2]} end
    return s
end
-- Outline split into 'per_side' dashes per edge (half duty).
function L.dotted_polygon(points,per_side)
    local s={}
    for i=1,#points do
        local a,b=points[i],points[i%#points+1]
        for k=0,per_side-1 do
            local t0,t1=(k+0.25)/per_side,(k+0.75)/per_side
            s[#s+1]={a[1]+(b[1]-a[1])*t0,a[2]+(b[2]-a[2])*t0,a[1]+(b[1]-a[1])*t1,a[2]+(b[2]-a[2])*t1}
        end
    end
    return s
end
function L.box(cx,cy,hw,hh)
    return L.polygon({{cx-hw,cy-hh},{cx+hw,cy-hh},{cx+hw,cy+hh},{cx-hw,cy+hh}})
end
-- Text. size_du = character height in DU. value = static string, or nil
-- with format + a text_using_parameter controller already in controllers.
-- stringdefs = {height, width}: DCS draws font_arial_17 with an em about
-- 0.94 * height high and 3.24 * width wide (measured on the 0.9.7 HMD in
-- DCS 2.9.31: with width = 0.56 * height the text came out twice as wide as
-- Arial). 0.30 gives the normal Arial shape.
L.CHAR_W=0.30
L.PASSES={{-0.00006,0.40},{0.00006,0.40},{0,1}}
L.PASSES_LIGHT={{0.00005,0.40},{0,1}}
L.PASS_ONE={{0,1}}
-- Text scale (2.0): every text size passed in is multiplied by L.TS (1 by
-- default; the PACS page sets it from config pacs_text so its text reads as
-- large as the HUD's). Side-rail legends (vertical letters) use L.TS_SIDE,
-- capped so that stacks on neighbouring buttons stay apart.
L.TS=1
L.TS_SIDE=nil
function L.text(name,parent,x,y,size_du,color,alignment,value,format,params,controllers,passes)
    local h=L.m(size_du*L.TS)
    local defs={h,h*L.CHAR_W,0,0}
    for k,pass in ipairs(passes or L.PASSES) do
        local e=CreateElement 'ceStringPoly'
        base(e,name..'_'..k,parent,{L.m(x)+pass[1],L.m(y),0},params,controllers)
        e.material=L.font(L.alpha(color,math.floor(color[4]*pass[2])))
        e.alignment=alignment or 'LeftCenter';e.stringdefs=defs
        if format then e.formats={format} else e.value=value end
        e.additive_alpha=true;clip(e)
        Add(e)
    end
end
-- Parameter-driven text: gates plus one value parameter.
function L.value_text(name,parent,x,y,size_du,color,alignment,format,param,gates,passes)
    local params,controllers=L.gate(gates)
    controllers[#controllers+1]={'text_using_parameter',L.param(params,param),0}
    L.text(name,parent,x,y,size_du,color,alignment,nil,format,params,controllers,passes)
end
-- "BBB-RRR" readout from two parameters, split at x_dash so it lines up
-- whatever the glyph widths: bearing right-aligned, "-range" left-aligned.
function L.br_text(name,parent,x_dash,y,size_du,color,bparam,rparam,gates)
    L.value_text(name..'_B',parent,x_dash,y,size_du,color,'RightCenter','%03.0f',bparam,gates)
    L.value_text(name..'_R',parent,x_dash,y,size_du,color,'LeftCenter','-%03.0f',rparam,gates)
end
-- Vertical legend: one character per line, centred on (x, y_centre).
function L.vtext(name,parent,x,y_centre,label,size_du,color,gates)
    local step=size_du*L.TS*1.12
    local top=y_centre+step*(#label-1)/2
    local params,controllers=L.gate(gates)
    for i=1,#label do
        local ch=label:sub(i,i)
        if ch~=' ' then L.text(name..'_'..i,parent,x,top-(i-1)*step,size_du,color,'CenterCenter',ch,nil,params,controllers,L.PASSES_LIGHT) end
    end
    return step*#label
end
-- Button legend (2.0). Side buttons (|x| > 0.8): letters stacked vertically;
-- top / bottom buttons: one horizontal line. gates: when it shows;
-- box_gates: when it is boxed.
L.LEGEND=0.046
function L.legend(name,parent,x,y,label,gates,box_gates,color)
    color=color or L.WHITE
    local w,h
    if math.abs(x)>0.8 then
        local ts=L.TS
        L.TS=math.min(L.TS,L.TS_SIDE or L.TS)
        local k=L.LEGEND*L.TS/0.046
        local span=L.vtext(name,parent,x,y,label,L.LEGEND,color,gates)
        w,h=0.034*k,span/2+0.012*k
        L.TS=ts
    else
        local k=L.LEGEND*L.TS/0.046
        -- top / bottom row legends sit at the glass edge: a larger one moves
        -- inward so its box stays on the glass
        if math.abs(y)>0.9 and k>1 then y=y-(y>0 and 1 or -1)*0.034*(k-1) end
        local p,c=L.gate(gates)
        L.text(name,parent,x,y,L.LEGEND,color,"CenterCenter",label,nil,p,c,L.PASSES_LIGHT)
        w,h=#label*L.LEGEND*L.TS*0.36+0.022*k,0.034*k
    end
    if box_gates then
        local list={}
        for _,g in ipairs(gates or {}) do list[#list+1]=g end
        for _,g in ipairs(box_gates) do list[#list+1]=g end
        local p,c=L.gate(list)
        L.line(name.."_BOX",parent,L.box(x,y,w,h),color,p,c,{nohalo=true})
    end
end
return L
