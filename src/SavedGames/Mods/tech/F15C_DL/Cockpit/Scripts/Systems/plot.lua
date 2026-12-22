-- Plot helpers in display units (DU). Bearings are radians clockwise from the
-- aircraft nose (screen up). 'view' = {ox, oy, k} with k = DU per metre.
return function(cfg)
local G={}
local xmin,xmax,ymin,ymax=cfg.plot[1],cfg.plot[2],cfg.plot[3],cfg.plot[4]
local g=cfg.glass
function G.inside(x,y) return x>=xmin and x<=xmax and y>=ymin and y<=ymax end
function G.on_glass(x,y) return x>=-g and x<=g and y>=-g and y<=g end
function G.view(range_nm,decentered)
    local oy=decentered and -cfg.decenter or 0
    return {ox=0,oy=oy,k=(cfg.compass-oy)/(range_nm*1852)}
end
-- TSD (2.0): the scale does not change with DCTR (the map has one tile set
-- per range): range = ownship to the range ring of radius cfg.compass.
function G.view_tsd(range_nm,decentered)
    return {ox=0,oy=decentered and -cfg.decenter or 0,k=cfg.compass/(range_nm*1852)}
end
function G.project(view,bearing_rad,distance_m)
    local r=distance_m*view.k
    return view.ox+r*math.sin(bearing_rad),view.oy+r*math.cos(bearing_rad),r
end
-- Liang-Barsky clip of P0->P1 against the glass box. Returns x0,y0,x1,y1 or nil.
function G.clip(x0,y0,x1,y1)
    local dx,dy=x1-x0,y1-y0
    local t0,t1=0,1
    for _,e in ipairs({{-dx,x0+g},{dx,g-x0},{-dy,y0+g},{dy,g-y0}}) do
        local p,q=e[1],e[2]
        if math.abs(p)<1e-12 then
            if q<0 then return nil end
        else
            local r=q/p
            if p<0 then if r>t1 then return nil elseif r>t0 then t0=r end
            else if r<t0 then return nil elseif r<t1 then t1=r end end
        end
    end
    return x0+t0*dx,y0+t0*dy,x0+t1*dx,y0+t1*dy
end
-- Drive one quantised line (root at x0,y0, rotated, LEN long) or hide it.
function G.line(h,x0,y0,x1,y1)
    local a,b,c,d=G.clip(x0,y0,x1,y1)
    if not a then h.ON:set(0);return end
    local dx,dy=c-a,d-b
    local len=math.sqrt(dx*dx+dy*dy)
    if len<0.004 then h.ON:set(0);return end
    h.X:set(a);h.Y:set(b);h.ANG:set(-math.atan2(dx,dy));h.LEN:set(len);h.ON:set(1)
end
return G
end
