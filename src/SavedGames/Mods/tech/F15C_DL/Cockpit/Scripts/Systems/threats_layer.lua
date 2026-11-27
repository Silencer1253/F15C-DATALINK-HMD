-- Threat rings. Reads the threat section (10 Hz), projects each site, and
-- drives a fixed set of ring slots. A ring is up to 64 short tangent dashes
-- placed at the projected radius (scales with range); dashes off the glass are
-- hidden. Small rings use every 2nd/4th/8th dash only: with the fixed dash
-- length they still close, and each hidden dash is one draw call saved.
-- Colour: 0 amber (radar on / unknown), 1 magenta (ownship inside the ring),
-- 2 gray (radar off or the site's radar is gone; overrides magenta).
return function(cfg,P,G)
local M={}
local N,D=cfg.threat_slots,cfg.threat_dashes
local g=cfg.glass
local sin,cos={},{}
for k=1,D do local a=2*math.pi*(k-1)/D;sin[k]=math.sin(a);cos[k]=math.cos(a) end
local slots={}
for i=1,N do
    local s={};local prefix='TH'..i..'_'
    for _,name in ipairs({'ON','X','Y','R','C','CODE','LBL'}) do s[name]=P(prefix..name) end
    s.dash={};s.cache={}
    for k=1,D do s.dash[k]=P(prefix..'D'..k);s.cache[k]=-1 end
    slots[i]=s
end
local count_param,age_param=P('THR_COUNT'),P('AGE_H')
local rows,stamp,age,used={},nil,999,0
local function set_dash(s,k,v) if s.cache[k]~=v then s.cache[k]=v;s.dash[k]:set(v) end end
-- Dashes for a ring of radius r (display units). With fewer dashes a ring
-- shows small gaps, with more the dash ends stick out past each other; the
-- switch points keep both under 0.0105 DU (0.6 mm on the glass).
local function dash_step(r)
    local step=(r<=0.079 and 8) or (r<=0.159 and 4) or (r<=0.318 and 2) or 1
    while step>1 and D%step~=0 do step=step/2 end
    return step
end
M.dash_step=dash_step
function M.initialize()
    rows={};stamp=nil;age=999;used=0
    for _,s in ipairs(slots) do s.ON:set(0);for k=1,D do s.cache[k]=-1;set_dash(s,k,0) end end
    count_param:set(0);age_param:set(age)
end
-- text: this layer's section of Logs/F15DL_data_v2.txt, or nil when the
-- file was missing or caught half-written (the last values are kept).
local ROW='^(%S+) (%S+) (%S+) (%S+) (%S+)$'
local function good(v) return v~=nil and v==v and v>-1e9 and v<1e9 end
function M.read(dt,text)
    local lines={}
    if text then for line in text:gmatch('[^\r\n]+') do lines[#lines+1]=line end end
    local st,n
    if lines[1] then st,n=lines[1]:match('^F15THR1 ([%d%.]+) (%d+)$') end
    st,n=tonumber(st),tonumber(n)
    local end_stamp=lines[#lines] and tonumber(lines[#lines]:match('^END ([%d%.]+)$'))
    local valid=st~=nil and n~=nil and #lines==n+2 and end_stamp==st
    if valid then
        local parsed={}
        for i=1,n do
            local a,b,c,d,e=lines[i+1]:match(ROW)
            a,b,c,d,e=tonumber(a),tonumber(b),tonumber(c),tonumber(d),tonumber(e)
            if not (good(a) and good(b) and good(c) and good(d) and good(e)) or d<0 or e<0 or e>1e6 then valid=false;break end
            parsed[i]={a,b,c,d,e}
        end
        if valid then
            if st~=stamp then age=0;stamp=st else age=age+dt end
            rows=parsed
        end
    end
    if not valid then age=age+dt end
    if age>2 then rows={} end
    age_param:set(math.min(age,999));count_param:set(#rows)
end
-- Some of the circle lies on the glass box: nearest box point within r and
-- farthest corner beyond r (otherwise the box is entirely inside the circle).
local function ring_visible(x,y,r)
    local nx=math.max(-g,math.min(g,x))-x;local ny=math.max(-g,math.min(g,y))-y
    local fx=math.max(math.abs(-g-x),math.abs(g-x));local fy=math.max(math.abs(-g-y),math.abs(g-y))
    return nx*nx+ny*ny<=r*r and fx*fx+fy*fy>=r*r
end
function M.project(view,enabled)
    local n=0
    if enabled then
        for _,row in ipairs(rows) do
            if n>=N then break end
            local x,y=G.project(view,math.rad(row[3]),row[4])
            local r=row[5]*view.k
            local label=G.on_glass(x,y)
            local ring=r>0.012 and ring_visible(x,y,r)
            if label or ring then
                n=n+1;local s=slots[n]
                s.X:set(x);s.Y:set(y);s.R:set(r);s.CODE:set(row[1]);s.LBL:set(label and 1 or 0)
                local color=0
                if row[2]==0 then color=2 elseif row[5]>0 and row[4]<row[5] then color=1 end
                s.C:set(color)
                local step=dash_step(r)
                for k=1,D do
                    local on=0
                    if ring and (k-1)%step==0 then
                        local dx,dy=x+r*sin[k],y+r*cos[k]
                        if dx>=-g and dx<=g and dy>=-g and dy<=g then on=1 end
                    end
                    set_dash(s,k,on)
                end
                s.ON:set(1)
            end
        end
    end
    for i=n+1,used do slots[i].ON:set(0) end
    used=n
end
return M
end
