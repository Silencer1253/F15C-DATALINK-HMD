-- Reads the radar section (10 Hz). The SIT shows the two scan-limit lines
-- from ownship out to the range circle (F-15E style; none in STT), the
-- radar acquisition cursor (TDC) where it lies on the SIT in RWS/TWS with the
-- altitude coverage beside it (thousands of feet: top over bottom, as on the
-- radar display), and a ring on the track next to the cursor.
return function(cfg,P,G)
local M={}
local function line(n) return {ON=P('L'..n..'_ON'),X=P('L'..n..'_X'),Y=P('L'..n..'_Y'),ANG=P('L'..n..'_ANG'),LEN=P('L'..n..'_LEN')} end
local left,right=line(1),line(2)
local radar_on=P('RADAR_ON')
local age_param=P('AGE_R')
local cur={ON=P('CUR_ON'),X=P('CUR_X'),Y=P('CUR_Y'),COV=P('COV_ON'),HI=P('COV_HI'),LO=P('COV_LO')}
local hk={ON=P('HK_ON'),X=P('HK_X'),Y=P('HK_Y')}
local map_param=P('TDC_MAP')
local row,stamp,age=nil,nil,999
local function hide_cursor() cur.ON:set(0);cur.COV:set(0);hk.ON:set(0) end
function M.initialize()
    row=nil;stamp=nil;age=999
    left.ON:set(0);right.ON:set(0);radar_on:set(0);age_param:set(age);hide_cursor();map_param:set(0)
end
-- text: this layer's section of Logs/F15DL_data_v2.txt, or nil when the
-- file was missing or caught half-written (the last values are kept).
-- v: 1 time, 2 on, 3 cursor, 4 az, 5 m, 6 sector, 7/8 left, 9/10 right,
-- 11 STT, 12 hook, 13 az, 14 m, 15 cov, 16 lo, 17 hi, 18 map
function M.read(dt,text)
    local body,last
    if text then body,last=text:match('^F15RAD2 ([^\r\n]+)\r?\nEND ([%d%.]+)\r?\n$') end
    local v={};local valid=body~=nil
    if body then for token in body:gmatch('%S+') do
        local n=tonumber(token)
        if not n or n~=n or math.abs(n)>1e12 then valid=false;break end
        v[#v+1]=n
    end end
    valid=valid and #v==18 and v[1]==tonumber(last)
    if valid then
        for _,i in ipairs({2,3,6,11,12,15}) do if v[i]~=0 and v[i]~=1 then valid=false end end
        for _,i in ipairs({4,7,9,13}) do if math.abs(v[i])>math.pi then valid=false end end
        for _,i in ipairs({5,8,10,14}) do if v[i]<0 or v[i]>1e7 then valid=false end end
        if math.abs(v[16])>1e5 or math.abs(v[17])>1e5 then valid=false end
    end
    if valid then
        if stamp~=v[1] then age=0;stamp=v[1] else age=age+dt end
        row=v
    else age=age+dt end
    if age>.5 then row=nil end
    age_param:set(math.min(age,999))
end
local function kft(m) return math.floor(m*3.280839895/1000+0.5) end
function M.project(view,range_nm)
    left.ON:set(0);right.ON:set(0)
    radar_on:set(row and row[2]==1 and 1 or 0)
    map_param:set(row and row[18] or 0)
    if not row or row[2]~=1 then hide_cursor();return end
    if row[6]==1 then
        -- 2.0: out to the range circle (radius cfg.compass about the display
        -- centre, F-15E style), never beyond the selected range
        local R=cfg.compass
        for _,s in ipairs({{left,row[7]},{right,row[9]}}) do
            local sa,ca=math.sin(s[2]),math.cos(s[2])
            local t=-view.oy*ca+math.sqrt(math.max(0,R*R-(view.oy*sa)^2))
            local x,y=G.project(view,s[2],math.min(range_nm*1852,t/view.k))
            G.line(s[1],view.ox,view.oy,x,y)
        end
    end
    -- Cursor (not in STT: then row 3-5 mark the tracked target for the lock line).
    local shown=false
    if row[3]==1 and row[11]==0 then
        local x,y=G.project(view,row[4],row[5])
        if G.inside(x,y) then
            cur.X:set(x);cur.Y:set(y);cur.ON:set(1);shown=true
            if row[15]==1 then cur.HI:set(kft(row[17]));cur.LO:set(kft(row[16]));cur.COV:set(1) else cur.COV:set(0) end
        end
    end
    if not shown then cur.ON:set(0);cur.COV:set(0) end
    hk.ON:set(0)
    if row[12]==1 and row[11]==0 then
        local x,y=G.project(view,row[13],row[14])
        if G.inside(x,y) then hk.X:set(x);hk.Y:set(y);hk.ON:set(1) end
    end
end
return M
end
