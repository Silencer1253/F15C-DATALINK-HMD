-- ARMT page data (2.0). Reads section A of the data file (stores per station,
-- selected station, gun rounds) and drives the page slots A1..A11:
--   A<n>_CODE weapon code (export/stores.lua), A<n>_N count, A<n>_SEL selected,
--   A<n>_ST status line: 0 none, 1 STBY (type selected), 2 RDY (selected),
--   3 SRM / 4 MRM (type not selected; AIM-7 and AIM-120 are MRM), 5 FUEL
-- plus ARM_OK, ARM_GUN (rounds), ARM_GUN10 (rounds in tens, as the FC3 MPCD
-- counts them) and per-type totals ARM_T9 / ARM_T7 / ARM_T120.
-- The slots follow the export's station order, which is FC3's own: pairs
-- from both ends of the mission-editor numbering (see Indicator/armt_page.lua).
return function(cfg,P)
local M={}
local N=11
local slot={}
for i=1,N do slot[i]={CODE=P('A'..i..'_CODE'),N=P('A'..i..'_N'),SEL=P('A'..i..'_SEL'),ST=P('A'..i..'_ST')} end
local p={}
for _,name in ipairs({'ARM_OK','ARM_GUN','ARM_GUN10','ARM_GUN_SEL','ARM_T9','ARM_T7','ARM_T120','AGE_A'}) do p[name]=P(name) end
local last_stamp,age=nil,999
local function clear()
    for _,s in ipairs(slot) do s.CODE:set(0);s.N:set(0);s.SEL:set(0);s.ST:set(0) end
    p.ARM_OK:set(0);p.ARM_GUN:set(-1);p.ARM_GUN10:set(-1);p.ARM_GUN_SEL:set(0);p.ARM_T9:set(0);p.ARM_T7:set(0);p.ARM_T120:set(0)
end
function M.initialize() last_stamp,age=nil,999;clear();p.AGE_A:set(age) end
local NINE={[1]=1,[2]=1,[3]=1,[4]=1,[12]=1}
local SEVEN={[5]=1,[6]=1,[7]=1,[11]=1}
local AMRAAM={[8]=1,[9]=1}
function M.read(dt,text)
    local lines={}
    if text then for line in text:gmatch('[^\r\n]+') do lines[#lines+1]=line end end
    local stamp,ok,n,sel,gun
    if lines[1] then stamp,ok,n,sel,gun=lines[1]:match('^ARM1 ([%d%.]+) (%d) (%d+) (%-?%d+) (%-?%d+)$') end
    stamp,ok,n,sel,gun=tonumber(stamp),tonumber(ok),tonumber(n),tonumber(sel),tonumber(gun)
    local e=lines[#lines] and tonumber(lines[#lines]:match('^END ([%d%.]+)$'))
    local valid=stamp and e==stamp and n and #lines==n+2
    if valid then
        if stamp~=last_stamp then age=0;last_stamp=stamp else age=age+dt end
        if ok~=1 then clear() else
            local t9,t7,t120=0,0,0
            local rows={}
            for i=1,n do
                local st,code,count=lines[i+1]:match('^P (%d+) (%d+) (%d+)$')
                st,code,count=tonumber(st),tonumber(code),tonumber(count)
                if st and code and count then
                    if NINE[code] then t9=t9+count elseif SEVEN[code] then t7=t7+count elseif AMRAAM[code] then t120=t120+count end
                    rows[st]={count>0 and code or 0,count}
                end
            end
            local function family(code) return NINE[code] and 1 or ((SEVEN[code] or AMRAAM[code]) and 2) or 0 end
            local selfam=rows[sel] and family(rows[sel][1]) or 0
            for i,s in ipairs(slot) do
                local r=rows[i]
                local code,count=r and r[1] or 0,r and r[2] or 0
                local fam=family(code)
                local st=0
                if code==10 then st=5
                elseif fam>0 then
                    if i==sel then st=2 elseif fam==selfam then st=1 else st=fam==1 and 3 or 4 end
                end
                s.CODE:set(code);s.N:set(count);s.SEL:set(i==sel and code>0 and 1 or 0);s.ST:set(st)
            end
            p.ARM_OK:set(1);p.ARM_GUN:set(gun or -1);p.ARM_GUN10:set((gun and gun>=0) and math.floor(gun/10)*10 or -1);p.ARM_GUN_SEL:set((sel==0 and (gun or -1)>=0) and 1 or 0)
            p.ARM_T9:set(t9);p.ARM_T7:set(t7);p.ARM_T120:set(t120)
        end
    else age=age+dt end
    if age>2 then clear() end
    p.AGE_A:set(math.min(age,999))
end
return M
end
