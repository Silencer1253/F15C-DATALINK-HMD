-- Element helpers for the helmet page. Positions are milliradians (mrad) from
-- the line of sight, x right, y up; SetScale(MILLYRADIANS) converts them.
-- Character heights are given in mrad as well and converted with GetScale(),
-- because string sizes are not scaled by SetScale. Moving controllers take
-- their parameters in mrad (multiplier GetScale()). Every element is
-- collimated (drawn at infinity: it stays on its target with either eye in VR).
-- 2.0 (hmd_config blend = 0): half-transparent colour, alpha-blended over the
-- view (not added as light), characters drawn twice side by side (bold).
-- Optional edge (outline > 0, off by default): the page is then built twice,
-- first as the edge (every line wider, every character four times a little
-- off its place, in the edge colour; element names end in _OL), then the
-- symbols. blend = 1: additive light as in 1.x. Same element types and
-- controllers as the MPCD page, plus collimated = true.
-- Size: every static position, shape, line width and character height given
-- here is multiplied by L.K (hmd_config scale). Movers placed by the device
-- in world angles (contacts, TD box) are not; head-fixed movers (the range
-- bar marks, in mrad up the bar) are, with head=true.
local L={}
local materials,fonts={},{}
local function key(c) return c[1]..','..c[2]..','..c[3]..','..c[4] end
function L.mat(c) local k=key(c);if not materials[k] then materials[k]=MakeMaterial(nil,c) end;return materials[k] end
function L.font(c) local k=key(c);if not fonts[k] then fonts[k]=MakeFont({used_DXUnicodeFontData='font_arial_17'},c) end;return fonts[k] end
L.count=0
function L.setup(H)
    L.S=GetScale()
    L.K=H.scale or 1
    L.W=H.stroke
    L.C=H.color
    L.TC=H.text_color or H.color
    L.ADD=H.blend==1
    L.OW=(not L.ADD) and (H.outline or 0) or 0
    L.OC=H.outline_color or {0,25,10,170}
    L.BOLD=H.bold or 0
    L.pass("main")
end
-- Build pass: "outline" (the edge, names + _OL) or "main".
function L.pass(mode)
    L.MODE=mode
    L.SFX=(mode=="outline") and "_OL" or ""
end
function L.outlined() return L.OW>0 end
function L.alpha(c,a) return {c[1],c[2],c[3],a} end
-- Gate list {{param,lo,hi},...} -> element_params, controllers.
function L.gate(list)
    local params,controllers={},{}
    for i,g in ipairs(list or {}) do params[i]=g[1];controllers[i]={'parameter_in_range',i-1,g[2],g[3]} end
    return params,controllers
end
function L.param(params,name) params[#params+1]=name;return #params-1 end

local function copy(t)
    if not t then return nil end
    local o={}
    for i,v in ipairs(t) do o[i]=type(v)=="table" and copy(v) or v end
    return o
end
local function base(e,name,parent,pos,params,controllers)
    e.name=name..L.SFX;e.parent_element=parent and parent..L.SFX;e.collimated=true
    if pos then e.init_pos=pos end
    if params and #params>0 then e.element_params=copy(params);e.controllers=copy(controllers) end
    L.count=L.count+1
end
function L.node(name,parent,pos,params,controllers)
    local e=CreateElement 'ceSimple'
    base(e,name,parent,pos and {pos[1]*L.K,pos[2]*L.K,0} or nil,params,controllers)
    Add(e)
    return name
end
-- Node placed by two mrad parameters (plus optional gates). head: the
-- parameters are display mrad (scaled with the page), not world angles.
function L.mover(name,parent,xparam,yparam,gates,head)
    local params,controllers=L.gate(gates)
    local k=head and L.S*L.K or L.S
    controllers[#controllers+1]={'move_left_right_using_parameter',L.param(params,xparam),k}
    controllers[#controllers+1]={'move_up_down_using_parameter',L.param(params,yparam),k}
    return L.node(name,parent,nil,params,controllers)
end
-- Node turned by a parameter in radians, counter-clockwise positive.
function L.rotor(name,parent,param,gates)
    local params,controllers=L.gate(gates)
    controllers[#controllers+1]={'rotate_using_parameter',L.param(params,param),1}
    return L.node(name,parent,nil,params,controllers)
end
function L.mesh(name,parent,verts,indices,color,params,controllers)
    local e=CreateElement 'ceMeshPoly'
    base(e,name,parent,nil,params,controllers)
    local v={}
    for i,p in ipairs(verts) do v[i]={p[1]*L.K,p[2]*L.K} end
    if L.MODE=="outline" then color=L.OC end
    e.primitivetype='triangles';e.vertices=v;e.indices=indices;e.material=L.mat(color)
    e.additive_alpha=L.ADD;e.h_clip_relation=h_clip_relations.NULL
    Add(e)
end
-- Segments {x1,y1,x2,y2} (mrad) -> quads of the given width (mrad).
function L.stroke(segments,width)
    local verts,indices={},{}
    for _,s in ipairs(segments) do
        local x1,y1,x2,y2=s[1],s[2],s[3],s[4]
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
function L.line(name,parent,segments,params,controllers,width,color)
    local w=width or L.W
    if L.MODE=="outline" then w=w+2*L.OW end
    local v,i=L.stroke(segments,w)
    L.mesh(name,parent,v,i,color or L.C,params,controllers)
end
-- Text; h = character height in mrad. value = fixed string, or nil with a
-- format and a text_using_parameter controller already in controllers.
-- Width 0.30 * height: DCS draws font_arial_17 3.24 * width wide per em
-- (measured in 0.9.7, where 0.56 came out twice as wide as Arial); see
-- the MPCD page's lib.lua.
L.CHAR_W=0.30
local function string_element(name,parent,x,y,h,alignment,value,format,params,controllers,color)
    local e=CreateElement 'ceStringPoly'
    base(e,name,parent,{x,y,0},params,controllers)
    local hs=h*L.K*L.S
    e.material=L.font(color)
    e.alignment=alignment or 'LeftCenter';e.stringdefs={hs,hs*L.CHAR_W,0,0}
    if format then e.formats={format} else e.value=value end
    e.additive_alpha=L.ADD;e.h_clip_relation=h_clip_relations.NULL
    Add(e)
end
-- Positions in mrad x L.K; bold: two copies b apart (b = bold x height),
-- the edge: four copies at the diagonals around them.
function L.text(name,parent,x,y,h,alignment,value,format,params,controllers,color)
    local X,Y=x*L.K,y*L.K
    local b=L.BOLD*h*L.K
    if L.MODE=="outline" then
        local dx,dy=L.OW*L.K*0.8+b/2,L.OW*L.K*0.8
        for k,o in ipairs({{-1,-1},{1,-1},{1,1},{-1,1}}) do
            string_element(name.."_"..k,parent,X+o[1]*dx,Y+o[2]*dy,h,alignment,value,format,params,controllers,L.OC)
        end
        return
    end
    string_element(name,parent,X-b/2,Y,h,alignment,value,format,params,controllers,color or L.TC)
    if b>0 then string_element(name.."_B",parent,X+b/2,Y,h,alignment,value,format,params,controllers,color or L.TC) end
end
function L.value_text(name,parent,x,y,h,alignment,format,param,gates,color)
    local params,controllers=L.gate(gates)
    controllers[#controllers+1]={'text_using_parameter',L.param(params,param),0}
    L.text(name,parent,x,y,h,alignment,nil,format,params,controllers,color)
end
-- Shapes (mrad). Angles clockwise from up.
function L.arc(cx,cy,r,from,to,n)
    local s={}
    for i=0,n-1 do
        local a,b=from+(to-from)*i/n,from+(to-from)*(i+1)/n
        s[#s+1]={cx+r*math.sin(a),cy+r*math.cos(a),cx+r*math.sin(b),cy+r*math.cos(b)}
    end
    return s
end
function L.circle(cx,cy,r,n) return L.arc(cx,cy,r,0,2*math.pi,n or 24) end
function L.dotted_circle(cx,cy,r,dashes)
    local s={}
    for i=0,dashes-1 do
        local a=2*math.pi*i/dashes
        for _,seg in ipairs(L.arc(cx,cy,r,a,a+math.pi/dashes,2)) do s[#s+1]=seg end
    end
    return s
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
    return {{cx-hw,cy-hh},{cx+hw,cy-hh},{cx+hw,cy+hh},{cx-hw,cy+hh}}
end
return L
