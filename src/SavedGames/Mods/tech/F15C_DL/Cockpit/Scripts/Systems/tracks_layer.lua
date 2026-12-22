-- Reads the track file (10 Hz) and projects tracks into display units every
-- update. Slots are filled nearest-first with tracks inside the plot area.
-- The ownship lock line (solid cyan) runs to the primary target and stops at
-- the glass edge when the target is beyond the display.
return function(cfg,P,G)
local M={}
local fields={'ON','X','Y','CLS','ROT','CV','ALT','AV','RDR','NUM'}
local H={}
for i=1,cfg.capacity do
    H[i]={};for _,name in ipairs(fields) do H[i][name]=P('T'..i..'_'..name) end
end
local source,count,overflow=P('SRC'),P('COUNT'),P('OVER')
local lock={ON=P('L3_ON'),X=P('L3_X'),Y=P('L3_Y'),ANG=P('L3_ANG'),LEN=P('L3_LEN')}
local age_param=P('AGE_T')
local rows,last_stamp,age,used={},nil,999,0
function M.initialize()
    rows={};last_stamp=nil;age=999;used=0
    for _,h in ipairs(H) do h.ON:set(0) end
    source:set(-1);count:set(0);overflow:set(0);lock.ON:set(0);age_param:set(age)
end
-- text: this layer's section of Logs/F15DL_data_v2.txt, or nil when the
-- file was missing or caught half-written (the last values are kept).
local ROW='^(%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)$'
local function good(v) return v~=nil and v==v and v>-1e12 and v<1e12 end
function M.read(dt,text)
    local lines={}
    if text then for line in text:gmatch('[^\r\n]+') do lines[#lines+1]=line end end
    local stamp,kind,n
    if lines[1] then stamp,kind,n=lines[1]:match('^F15TRK2 ([%d%.]+) (%d+) (%d+)$') end
    stamp,kind,n=tonumber(stamp),tonumber(kind),tonumber(n)
    local end_stamp=lines[#lines] and tonumber(lines[#lines]:match('^END ([%d%.]+)$'))
    local valid=stamp~=nil and n~=nil and #lines==n+2 and end_stamp==stamp
    if valid then
        local parsed={}
        for i=1,n do
            local a,b,c,d,e,f,g,h,k=lines[i+1]:match(ROW)
            a,b,c,d,e,f,g,h,k=tonumber(a),tonumber(b),tonumber(c),tonumber(d),tonumber(e),tonumber(f),tonumber(g),tonumber(h),tonumber(k)
            if not (good(a) and good(b) and good(c) and good(d) and good(e) and good(f) and good(g) and good(h) and good(k)) then
                valid=false;break
            end
            parsed[i]={a,b,c,d,e,f,g,h,k}
        end
        if valid then
            if stamp~=last_stamp then age=0;last_stamp=stamp else age=age+dt end
            rows=parsed;source:set(kind==2 and -1 or kind)
        end
    end
    if not valid then age=age+dt end
    if age>1 then rows={};source:set(-1) end
    age_param:set(math.min(age,999))
end
-- The rows of the last good track section and their source (1 WORLD, 0
-- own sensor, -1 none), for the VSD (Systems/vsd_layer.lua).
function M.rows() return rows,source:get() end
function M.project(view)
    local n,visible=0,0
    lock.ON:set(0)
    for _,row in ipairs(rows) do
        local bearing=math.rad(row[3])
        local x,y=G.project(view,bearing,row[4])
        if row[7]==1 and lock.ON:get()<.5 then G.line(lock,view.ox,view.oy,x,y) end
        if G.inside(x,y) then
            visible=visible+1
            if n<cfg.capacity then
                n=n+1;local h=H[n]
                h.ON:set(1);h.X:set(x);h.Y:set(y)
                local class=row[2];h.CLS:set((class>=0 and class<=5) and class or 0)
                local course_ok=row[6]>=-180 and row[6]<=180
                h.CV:set(course_ok and 1 or 0);h.ROT:set(course_ok and -math.rad(row[6]) or 0)
                local alt_ok=row[5]>-500 and row[5]<40000
                h.ALT:set(alt_ok and math.max(0,math.floor(row[5]*3.280839895/1000+.5)) or 0)
                h.AV:set(alt_ok and 1 or 0)
                h.RDR:set(row[8]);h.NUM:set(row[9])
            end
        end
    end
    for i=n+1,used do H[i].ON:set(0) end
    used=n
    count:set(#rows);overflow:set(math.max(0,visible-cfg.capacity))
end
return M
end
