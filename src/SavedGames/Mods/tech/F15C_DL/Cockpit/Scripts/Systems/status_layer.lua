-- Reads the 10 Hz status file: primary target, type name, countermeasures,
-- weapons, bearing/range readouts, bullseye and route. One timestamp per file.
-- Also draws the route (steerpoint circles + clipped legs) and bullseye.
return function(cfg,P,G,type_info)
local M={}
local p={}
for _,name in ipairs({'D_EXPORT','D_SCAN','D_LOCKS','D_RADAR','D_EOS','RMODE',
    'TGT_ON','TGT_SRC','TGT_CLS','TGT_ALTK','TGT_ALT_OK','TGT_GS','TGT_GS_OK','TYPE_ON','TYPE_X',
    'CHF','FLR','CHF_OK','FLR_OK','W_OK','W9','W7','W120','GUN','WSEL',
    'TBR_ON','TBR_B','TBR_R','BO_ON','BO_B','BO_R','BT_ON','BT_B','BT_R',
    'BULL_ON','BULL_X','BULL_Y','AGE_S','ROUTE_N'}) do p[name]=P(name) end
local chars={}
for i=1,cfg.type_length do chars[i]=P('TYPE_C'..i) end
local steer={}
for i=1,cfg.route_points do steer[i]={ON=P('S'..i..'_ON'),X=P('S'..i..'_X'),Y=P('S'..i..'_Y')} end
local legs={}
for i=1,cfg.route_points-1 do local n=3+i;legs[i]={ON=P('L'..n..'_ON'),X=P('L'..n..'_X'),Y=P('L'..n..'_Y'),ANG=P('L'..n..'_ANG'),LEN=P('L'..n..'_LEN')} end
local TYPE_PITCH=cfg.type_pitch
local last_stamp,age=nil,999
local route,bull={},nil -- route: {{bearing_deg,distance_m},...}; bull: {bearing_deg,distance_m}
local function clear_target()
    p.TGT_ON:set(0);p.TGT_SRC:set(0);p.TGT_ALT_OK:set(0);p.TGT_GS_OK:set(0);p.TYPE_ON:set(0)
    for _,h in ipairs(chars) do h:set(32) end
end
local function clear_all()
    p.D_EXPORT:set(0);p.RMODE:set(-1);clear_target()
    p.CHF_OK:set(0);p.FLR_OK:set(0);p.W_OK:set(0)
    p.TBR_ON:set(0);p.BO_ON:set(0);p.BT_ON:set(0)
    route={};bull=nil;p.ROUTE_N:set(0)
end
function M.initialize()
    last_stamp=nil;age=999;route={};bull=nil
    for _,h in pairs(p) do h:set(0) end
    p.RMODE:set(-1);p.CHF:set(-1);p.FLR:set(-1);p.GUN:set(-1);p.AGE_S:set(age)
    for _,h in ipairs(chars) do h:set(32) end
    for _,s in ipairs(steer) do s.ON:set(0) end
    for _,l in ipairs(legs) do l.ON:set(0) end
end
local function numbers(line)
    local v={}
    for token in line:gmatch('%S+') do v[#v+1]=tonumber(token) end
    return v
end
-- text: this layer's section of Logs/F15DL_data_v2.txt, or nil when the
-- file was missing or caught half-written (the last values are kept).
function M.read(dt,text)
    local lines={}
    if text then for line in text:gmatch('[^\r\n]+') do local key=line:match('^(%w+) ');if key then lines[key]=line end end end
    local function fields(key) return lines[key] and numbers(lines[key]:sub(#key+2)) or {} end
    local head=fields('F15SNS2')
    local stamp=head[1]
    local end_stamp=lines.END and tonumber(lines.END:match('^END ([%d%.]+)$'))
    local valid=stamp~=nil and #head==7 and end_stamp==stamp
    if valid then
        for _,key in ipairs({'TGT1','CM1','WPN1','BR1','BUL1','RTE1'}) do
            if fields(key)[1]~=stamp then valid=false end
        end
    end
    if valid then
        if stamp~=last_stamp then age=0;last_stamp=stamp else age=age+dt end
    else age=age+dt end
    p.AGE_S:set(math.min(age,999))
    if age>1 then clear_all();return end
    -- A torn or half-written file keeps the previous values until it is stale.
    if not valid then return end
    p.D_EXPORT:set(head[2]);p.D_SCAN:set(head[3]);p.D_LOCKS:set(head[4]);p.D_RADAR:set(head[5]);p.D_EOS:set(head[6])
    p.RMODE:set(head[7])
    -- TGT1: source 1 = primary target, 2 = track at the radar cursor.
    local t=fields('TGT1')
    if #t==10 and t[2]==1 and t[3]>=0 and (t[10]==1 or t[10]==2) then
        p.TGT_ON:set(1);p.TGT_SRC:set(t[10])
        p.TGT_CLS:set((t[7]>=0 and t[7]<=3) and t[7] or 0)
        local alt_ok=t[6]>-500 and t[6]<40000
        p.TGT_ALTK:set(alt_ok and math.floor(t[6]*3.280839895/100+.5)/10 or 0);p.TGT_ALT_OK:set(alt_ok and 1 or 0)
        local gs_ok=t[9]>=0 and t[9]<5000
        p.TGT_GS:set(gs_ok and math.floor(t[9]+.5) or 0);p.TGT_GS_OK:set(gs_ok and 1 or 0)
        local label=type_info.decode(lines.TYPE1,stamp)
        p.TYPE_ON:set(1);p.TYPE_X:set(-#label*TYPE_PITCH)
        for i,h in ipairs(chars) do h:set(label:byte(i) or 32) end
    else clear_target() end
    local cm=fields('CM1')
    local chaff,flare=cm[2],cm[3]
    p.CHF_OK:set(chaff and chaff>=0 and 1 or 0);p.CHF:set(chaff or -1)
    p.FLR_OK:set(flare and flare>=0 and 1 or 0);p.FLR:set(flare or -1)
    local w=fields('WPN1')
    if #w>=7 and w[2]==1 then -- 0.9.12 adds the variant code (8th field)
        p.W_OK:set(1);p.W9:set(w[3]);p.W7:set(w[4]);p.W120:set(w[5]);p.GUN:set(w[6]);p.WSEL:set(w[7])
    else p.W_OK:set(0) end
    local b=fields('BR1')
    if #b==10 then
        p.TBR_ON:set(b[2]);p.TBR_B:set(b[3]);p.TBR_R:set(b[4])
        p.BO_ON:set(b[5]);p.BO_B:set(b[6]);p.BO_R:set(b[7])
        p.BT_ON:set(b[8]);p.BT_B:set(b[9]);p.BT_R:set(b[10])
    end
    local u=fields('BUL1')
    bull=(#u==4 and u[2]==1 and u[4]>=0) and {u[3],u[4]} or nil
    local r=fields('RTE1');route={}
    local n=r[2] or 0
    if #r==2+2*n and n<=cfg.route_points then
        for i=1,n do local d=r[2+2*i];if d and d>=0 then route[#route+1]={r[1+2*i],d} end end
    end
    p.ROUTE_N:set(#route)
end
function M.project(view)
    local pts={}
    for i,s in ipairs(steer) do
        local q=route[i]
        if q then
            local x,y=G.project(view,math.rad(q[1]),q[2])
            pts[i]={x,y}
            if G.inside(x,y) then s.X:set(x);s.Y:set(y);s.ON:set(1) else s.ON:set(0) end
        else s.ON:set(0) end
    end
    for i,l in ipairs(legs) do
        local a,b=pts[i],pts[i+1]
        if a and b then G.line(l,a[1],a[2],b[1],b[2]) else l.ON:set(0) end
    end
    p.BULL_ON:set(0)
    if bull then
        local x,y=G.project(view,math.rad(bull[1]),bull[2])
        if G.inside(x,y) then p.BULL_X:set(x);p.BULL_Y:set(y);p.BULL_ON:set(1) end
    end
end
return M
end
