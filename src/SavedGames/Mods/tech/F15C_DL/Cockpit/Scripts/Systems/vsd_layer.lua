-- VSD layer (2.0): the upper-left radar display (B-scope), laid out after the
-- F-15C VSD of the reference pictures, with the datalink picture added in the
-- F-15E style. Runs in the PACS device (110); the page is
-- Indicator/vsd_page.lua. Parameters F15VSD_*, numbers only.
-- Inputs: export sections V (VSD1, radar picture), S (TGT1 target, DLZ2
-- launch zone, TOF1 missile times, WPN1 selected weapon, RTE1 route),
-- P (ground speed), the track rows (Systems/tracks_layer.lua) and the
-- cockpit's own attitude and heading.
-- B-scope: x = azimuth / half scale (sight.scale.azimuth) x GRID, y = range
-- from -GRID (0) to +GRID (the range scale). Elevation scale on the left
-- edge: ELEV degrees per display unit.
-- Contacts, WORLD source (datalink picture): every aircraft is a datalink
-- symbol - friendly circle (green), hostile triangle (red), unknown square
-- (yellow); dashed until locked, solid when locked, a star for the primary
-- target; altitude in thousands above it. A contact the own radar also sees
-- gets the VSD search symbol (green square) inside. SENSOR source (no
-- datalink picture): VSD radar symbols only - search square, TWS track with
-- a short heading vector, secondary target box (medium vector), primary
-- target box with a triangle (long vector).
-- The azimuth caret and the bar number follow a simulated antenna sweep over
-- the exported scan zone (FC3 does not export the antenna position): an
-- animation, at SWEEP degrees per second, one bar per sweep.
return function(cfg,read_cockpit)
local M={}
local writes=0
local function P(name)
    local h=get_param_handle("F15VSD_"..name)
    local last
    return {set=function(_,v) if v~=last then last=v;writes=writes+1;h:set(v) end end}
end
local GRID=0.875      -- half size of the B-scope box (display units)
local ELEV=30         -- elevation scale: degrees per display unit
local PITCH=30        -- horizon line: degrees of pitch per display unit
local SWEEP=70        -- simulated antenna sweep, degrees per second
local BAR_SPACING=2.5 -- degrees of elevation per bar (bar count estimate)
local SLOTS=cfg.vsd_slots or 24
local KT=1.94384449
local p={}
for _,n in ipairs({"ON","RDR","RNG","MODE","BARS","BAR","PRF","SCAN_ON","SCAN_L","SCAN_R","AZC_ON","AZC_X",
    "ELC_ON","ELC_Y","COV_ON","COV_HI_Y","COV_LO_Y","COV_HI","COV_LO","ACQ_ON","ACQ_X","ACQ_Y",
    "HOR_ON","HOR_Y","HOR_ROT","TGT_ON","TGT_KTAS","TGT_ASP","TGT_SIDE","TGT_HDG","ALT_ON","ALT_K","ALT_H",
    "MSL_ON","TTA_ON","TTA","TTI","CLS_ON","CLS","RC_ON","RC_Y","DLZ_ON","RAERO_Y","RPI_ON","RPI_Y","RTR_Y","RMIN_Y",
    "GS_ON","GS","DST_ON","DST_BRG","DST_RNG","TOF_ON","TOF","TAS_ON","TAS","DEST_ON","DEST_X","DEST_Y","DEST_N",
    "ASE_ON","ASE_R","DOT_X","DOT_Y","ID_ON","ID_X","ID_Y","AGE"}) do p[n]=P(n) end
local slot={}
local FIELDS={"ON","X","Y","RS","DL","DASH","STAR","ROT","ALT","ALTON"}
for i=1,SLOTS do
    slot[i]={}
    for _,f in ipairs(FIELDS) do slot[i][f]=P("C"..i.."_"..f) end
end
local used=0
local v=nil          -- last VSD1 fields
local age=999
local sweep_t=0
local st={}          -- status fields
local gs=nil

local function numbers(text,key)
    local line=text and (text:match("^"..key.." [^\n]*") or text:match("\n"..key.." [^\n]*"))
    local f={}
    if line then for x in line:gsub("^%s+",""):sub(#key+2):gmatch("%S+") do f[#f+1]=tonumber(x) or 0/0 end end
    return f
end
local function ok(x) return type(x)=="number" and x==x and x>-1e9 and x<1e9 end
local function wrap(d) return (d+180)%360-180 end
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end

function M.initialize()
    v=nil;age=999;sweep_t=0;st={};gs=nil
    p.ON:set(0)
    for i=1,used do slot[i].ON:set(0) end
    for i=1,SLOTS do slot[i].ON:set(0) end
    used=0
end
-- dt: seconds since the last call with data; sections: the parsed data file
-- (nil when nothing new arrived).
function M.read(dt,sections)
    if sections then
        local f=numbers(sections.V,"VSD1")
        if #f==19 and ok(f[1]) then v=f;age=0 else age=age+dt end
        local s=sections.S
        if s then
            st.tgt=numbers(s,"TGT1");st.dlz=numbers(s,"DLZ2");st.tof=numbers(s,"TOF1")
            st.wpn=numbers(s,"WPN1");st.rte=numbers(s,"RTE1")
        end
        local pos=numbers(sections.P,"POS1")
        gs=(pos[2]==1 and ok(pos[7]) and pos[7]>=0) and pos[7] or nil
    else age=age+dt end
    p.AGE:set(math.min(age,999))
end

-- Track rows: id class bearing distance alt course lock radar number.
local function contacts(rows,source,scale,half,rmode)
    local n=0
    local pdt=nil
    if rows and scale>0 and half>0 then
        local hd=math.deg(half)
        for _,row in ipairs(rows) do
            if n>=SLOTS then break end
            local cls,bearing,dist=row[2],row[3],row[4]
            if cls~=4 and cls~=5 and math.abs(bearing)<=hd and dist>=0 and dist<=scale then
                n=n+1
                local h=slot[n]
                local x,y=bearing/hd*GRID,-GRID+dist/scale*2*GRID
                h.ON:set(1);h.X:set(x);h.Y:set(y)
                local course_ok=row[6]>=-180 and row[6]<=180
                h.ROT:set(course_ok and -math.rad(row[6]) or 0)
                local lock,radar=row[7],row[8]
                local rs,dl,dash,star,vec=0,0,0,0,0
                if source==1 then
                    dl=(cls==1 or cls==3) and 1 or (cls==2 and 2 or 3)
                    if lock==1 then star=1 elseif lock==0 then dash=1 end
                    if lock==0 and radar==1 then rs=1 end
                else
                    rs=lock==1 and 4 or (lock==2 and 3 or (rmode==2 and 2 or 1))
                end
                if not course_ok and (rs==2 or rs==3 or rs==4) then rs=rs==2 and 1 or rs end
                h.RS:set(rs);h.DL:set(dl);h.DASH:set(dash);h.STAR:set(star)
                local alt_ok=row[5]>-500 and row[5]<40000
                h.ALT:set(alt_ok and math.max(0,math.floor(row[5]*3.280839895/1000+.5)) or 0)
                h.ALTON:set((dl>0 and alt_ok) and 1 or 0)
                if lock==1 then pdt={x,y} end
            end
        end
    end
    for i=n+1,used do slot[i].ON:set(0) end
    used=n
    return pdt
end

local function hide()
    p.ON:set(0)
    for i=1,used do slot[i].ON:set(0) end
    used=0
end

-- Every device update (20 Hz): dt seconds; rows/source from the track layer.
function M.update(dt,rows,source)
    if not v or age>2 or v[2]~=1 then hide();return end
    p.ON:set(1)
    local rmode,prf_cur,prf_sel=v[3],v[4],v[5]
    local scale,half,center,width,el_c,el_size=v[6],v[7],v[8],v[9],v[10],v[11]
    local radar_on=rmode>0 and 1 or 0
    if rmode<0 then radar_on=0 end
    p.RDR:set(radar_on)
    p.MODE:set(rmode)
    p.RNG:set(math.floor(scale/1852+0.5))
    p.PRF:set(prf_cur>0 and prf_cur or prf_sel)
    if half<=0 then half=math.rad(60) end
    local hd=math.deg(half)
    -- scan zone, simulated sweep, bars
    local bars=clamp(math.floor(math.deg(el_size)/BAR_SPACING+0.5),1,8)
    p.BARS:set(bars)
    local w=math.deg(width)
    local scan=radar_on==1 and rmode~=3 and w>0
    p.SCAN_ON:set(scan and 1 or 0)
    local cdeg=math.deg(center)
    p.SCAN_L:set(clamp((cdeg-w/2)/hd,-1,1)*GRID);p.SCAN_R:set(clamp((cdeg+w/2)/hd,-1,1)*GRID)
    local tgt=st.tgt or {}
    local has_tgt=tgt[2]==1 and tgt[10]==1 and ok(tgt[3]) and ok(tgt[4])
    if scan then
        sweep_t=sweep_t+dt
        local period=math.max(0.2,w/SWEEP)
        local k=math.floor(sweep_t/period)
        local phase=(sweep_t%period)/period
        if k%2==1 then phase=1-phase end
        p.BAR:set(k%bars+1)
        p.AZC_ON:set(1);p.AZC_X:set(clamp((cdeg-w/2+phase*w)/hd,-1,1)*GRID)
    elseif radar_on==1 and rmode==3 and has_tgt then
        p.BAR:set(1)
        p.AZC_ON:set(1);p.AZC_X:set(clamp(tgt[4]/hd,-1,1)*GRID)
    else p.BAR:set(1);p.AZC_ON:set(0) end
    local el=math.deg(el_c)
    p.ELC_ON:set(radar_on);p.ELC_Y:set(clamp(el/ELEV,-GRID,GRID))
    local cov=radar_on==1 and v[12]==1
    p.COV_ON:set(cov and 1 or 0)
    if cov then
        local s=math.deg(el_size)/2
        p.COV_HI_Y:set(clamp((el+s)/ELEV,-GRID,GRID));p.COV_LO_Y:set(clamp((el-s)/ELEV,-GRID,GRID))
        local function k(m) local ft=m*3.280839895/1000;return ft>=0 and math.floor(ft+0.5) or -math.floor(-ft+0.5) end
        p.COV_HI:set(k(v[14]));p.COV_LO:set(k(v[13]))
    end
    -- acquisition symbol (RWS / TWS)
    local acq=radar_on==1 and (rmode==1 or rmode==2) and v[15]==1
    p.ACQ_ON:set(acq and 1 or 0)
    if acq then p.ACQ_X:set(v[16]*GRID);p.ACQ_Y:set(-GRID+clamp(v[17],0,1)*2*GRID) end
    -- horizon from the cockpit's attitude
    local pitch,roll=read_cockpit("getPitch"),read_cockpit("getRoll")
    if pitch and roll then
        p.HOR_ON:set(1);p.HOR_Y:set(clamp(-math.deg(pitch)/PITCH,-1.5,1.5));p.HOR_ROT:set(roll)
    else p.HOR_ON:set(0) end
    local mh=read_cockpit("getMagneticHeading") or read_cockpit("getHeading")
    -- primary target: window 1 (KTAS, aspect, heading), window 4 (altitude),
    -- closure and range caret, launch zone
    p.TGT_ON:set(has_tgt and 1 or 0)
    local rng=has_tgt and tgt[3] or nil
    if has_tgt then
        p.TGT_KTAS:set(ok(tgt[9]) and tgt[9]>=0 and tgt[9] or 0)
        local course=ok(tgt[5]) and tgt[5]>=-180 and tgt[5]<=180 and tgt[5] or nil
        if course then
            local theta=wrap(tgt[4]+180-course)
            p.TGT_ASP:set(math.floor((180-math.abs(theta))/10+0.5));p.TGT_SIDE:set(theta>=0 and 1 or 0)
            p.TGT_HDG:set(mh and (math.deg(mh)+course)%360 or (course%360))
        else p.TGT_ASP:set(-1) end
        local alt_ok=ok(tgt[6]) and tgt[6]>-500 and tgt[6]<40000
        p.ALT_ON:set(alt_ok and 1 or 0)
        if alt_ok then
            local ft=math.max(0,math.floor(tgt[6]*3.280839895/100+0.5))
            p.ALT_K:set(math.floor(ft/10));p.ALT_H:set(ft%10)
        end
        local cl=ok(tgt[8]) and tgt[8]>-9999 and tgt[8]
        p.CLS_ON:set(cl and 1 or 0);if cl then p.CLS:set(cl*KT) end
    else p.ALT_ON:set(0);p.CLS_ON:set(0) end
    local function yr(r) return -GRID+r/scale*2*GRID end
    p.RC_ON:set((rng and scale>0 and rng<=scale) and 1 or 0)
    if rng and scale>0 then p.RC_Y:set(yr(math.min(rng,scale))) end
    local z=st.dlz or {}
    local dlz=has_tgt and #z==8 and z[2]==1 and ok(z[3]) and z[3]>0 and scale>0
    p.DLZ_ON:set(dlz and 1 or 0)
    if dlz then
        p.RAERO_Y:set(yr(math.min(z[3],scale)))
        p.RPI_ON:set((ok(z[4]) and z[4]>0 and z[4]<=scale) and 1 or 0);p.RPI_Y:set(yr(math.min(math.max(z[4],0),scale)))
        p.RTR_Y:set(yr(math.min(math.max(z[5],0),scale)));p.RMIN_Y:set(yr(math.min(math.max(z[6],0),scale)))
    end
    -- missile times: before launch window 3 "nnSEC"; after launch window 1
    local tof=st.tof or {}
    local inflight=ok(tof[3]) and tof[3]>0
    p.MSL_ON:set(inflight and 1 or 0)
    if inflight then
        p.TTI:set(math.floor(tof[3]+0.5))
        local tta=ok(tof[4]) and tof[4]>0
        p.TTA_ON:set(tta and 1 or 0);if tta then p.TTA:set(math.floor(tof[4]+0.5)) end
    end
    local pre=has_tgt and not inflight and ok(tof[2]) and tof[2]>0
    p.TOF_ON:set(pre and 1 or 0);if pre then p.TOF:set(math.floor(tof[2]+0.5)) end
    -- ASE circle with an AIM-7 / AIM-120 and a lock: grows from the maximum
    -- range in to the no-escape range; steering dot at the target's azimuth
    local wpn=st.wpn or {}
    local mrm=wpn[2]==1 and (wpn[7]==2 or wpn[7]==3)
    p.ASE_ON:set((mrm and has_tgt and radar_on==1) and 1 or 0)
    if mrm and has_tgt then
        local r=0.14
        if dlz and ok(z[5]) and z[3]>z[5] then r=0.14+0.36*clamp((z[3]-rng)/(z[3]-z[5]),0,1) end
        p.ASE_R:set(math.floor(r*20+0.5)/20)
        local d=clamp(tgt[4]/hd*2,-1,1)*r
        p.DOT_X:set(d);p.DOT_Y:set(0)
    end
    -- window 3: ground speed, destination bearing-range, true airspeed
    p.GS_ON:set(gs and 1 or 0);if gs then p.GS:set(gs*KT) end
    local tas=v[18]
    p.TAS_ON:set(tas>=0 and 1 or 0);if tas>=0 then p.TAS:set(tas*KT) end
    local rte=st.rte or {}
    local dest=(rte[2] or 0)>=1 and ok(rte[3]) and ok(rte[4]) and rte[4]>=0
    p.DST_ON:set(dest and 1 or 0);p.DEST_ON:set((dest and scale>0) and 1 or 0)
    if dest then
        p.DST_BRG:set(mh and (math.deg(mh)+rte[3])%360 or rte[3]%360);p.DST_RNG:set(rte[4]/1852)
        if scale>0 then
            p.DEST_X:set(clamp(rte[3]/hd,-1,1)*GRID);p.DEST_Y:set(clamp(yr(rte[4]),-GRID,GRID))
        end
        p.DEST_N:set(v[19]>=0 and v[19] or 0)
    end
    local pdt=contacts(radar_on==1 and rows or (source==1 and rows) or nil,source,scale,half,rmode)
    p.ID_ON:set(pdt and 1 or 0)
    if pdt then p.ID_X:set(pdt[1]);p.ID_Y:set(pdt[2]-0.075) end
end
function M.take_writes() local w=writes;writes=0;return w end
return M
end
