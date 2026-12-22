-- Builds the helmet page with the stubbed element API and validates the tree.
-- usage: lua5.1 sim_hmd_indicator.lua <out_hmd_elements.json>
local S=dofile((os.getenv('F15_ROOT') or '..')..'/tests/stub_common.lua')
local scripts=S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/'
LockOn_Options={script_path=scripts,common_script_path=(os.getenv('F15_ROOT') or '..')..'/tests/stubs/common/'}
function get_aircraft_type() return 'F-15C' end
creators,indicators=nil,nil
dofile(scripts..'device_init.lua')
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
local last=indicators[#indicators]
check('device_init: HMD device 111 (avLuaDevice) and its indicator, listed last (drawn after the VSD frame and the PACS page)',
    creators[111] and creators[111][1]=='avLuaDevice' and creators[111][2]==scripts..'Systems/hmd_device.lua'
    and last[1]=='ccIndicator' and last[2]==scripts..'Indicator/hmd_init.lua' and last[3]==111 and #indicators>=4)
check('device_init: SIT device and page unchanged',creators[110][2]==scripts..'Systems/f15dl_device.lua'
    and indicators[1][2]==scripts..'Indicator/mpcd_init.lua' and indicators[1][3]==110)
dofile(scripts..'Indicator/hmd_init.lua')
check('HELMET indicator, after the post effects (GENERAL_AFTER_POSTEFFECTS + HUD_ONLY_VIEW_AFTER_POSTEFFECTS, as the A-10C II HMCS)',
    indicator_type==indicator_types.HELMET and indicator_type==2 and purposes[1]==8 and purposes[2]==9 and #purposes==2)
-- hmd_user.lua after_posteffects = 0: the 1.x general pass
local user_path=S.WRITEDIR..'Mods/tech/F15C_DL/hmd_user.lua'
local kept=S.read(user_path)   -- a user file already there (render runs) is put back afterwards
S.write(user_path,'return {after_posteffects=0}\n')
dofile(scripts..'Indicator/hmd_init.lua')
if kept then S.write(user_path,kept) else os.remove(user_path) end
check('hmd_user.lua after_posteffects = 0: GENERAL + HUD_ONLY_VIEW',purposes[1]==render_purpose.GENERAL
    and purposes[2]==render_purpose.HUD_ONLY_VIEW and #purposes==2)
check('one page',page_subsets[1]==scripts..'Indicator/hmd_page.lua' and pages[1][1]==1 and init_pageID==1)
-- a later DCS whose devices_defs.lua defines render_purpose.HMD_ONLY_VIEW gets it added
os.execute('mkdir -p /tmp/f15_common_hmd')
S.write('/tmp/f15_common_hmd/devices_defs.lua',S.read((os.getenv('F15_ROOT') or '..')..'/tests/stubs/common/devices_defs.lua')..'render_purpose.HMD_ONLY_VIEW=17\n')
LockOn_Options.common_script_path='/tmp/f15_common_hmd/'
dofile(scripts..'Indicator/hmd_init.lua')
check('HMD_ONLY_VIEW added when the game defines it',purposes[3]==17 and #purposes==3)
LockOn_Options.common_script_path=(os.getenv('F15_ROOT') or '..')..'/tests/stubs/common/'
dofile(scripts..'Indicator/hmd_init.lua')
ELEMENTS={}
local t0=os.clock()
dofile(page_subsets[1])
local dt=os.clock()-t0
check('page uses MILLYRADIANS',SCALE==MILLYRADIANS)
-- Size factor and colours as the page read them (hmd_config + hmd_user.lua).
local H=dofile(scripts..'hmd_settings.lua')(scripts,S.WRITEDIR..'Mods/tech/F15C_DL/')
local K=H.scale
local names,errors={},{}
local allowed_props={kind=1,name=1,parent_element=1,collimated=1,init_pos=1,element_params=1,controllers=1,
    primitivetype=1,vertices=1,indices=1,material=1,additive_alpha=1,h_clip_relation=1,alignment=1,stringdefs=1,formats=1,value=1}
local allowed_ctrl={parameter_in_range=4,move_left_right_using_parameter=3,move_up_down_using_parameter=3,
    rotate_using_parameter=3,text_using_parameter=3}
local alignments={LeftCenter=1,CenterCenter=1,RightCenter=1}
local counts,params={},{}
local max_extent=0
for i,e in ipairs(ELEMENTS) do
    counts[e.kind]=(counts[e.kind] or 0)+1
    if not e.name then errors[#errors+1]='element '..i..' has no name' end
    if names[e.name] then errors[#errors+1]='duplicate name '..tostring(e.name) end
    if e.parent_element and not names[e.parent_element] then errors[#errors+1]='parent not yet defined: '..tostring(e.parent_element)..' for '..e.name end
    if not e.parent_element and e.name~='F15HMD_ROOT' then errors[#errors+1]='second root '..e.name end
    names[e.name]=e
    for k,_ in pairs(e) do if not allowed_props[k] then errors[#errors+1]='unexpected property '..k..' on '..e.name end end
    if e.collimated~=true then errors[#errors+1]='not collimated: '..e.name end
    local np=e.element_params and #e.element_params or 0
    for _,p in ipairs(e.element_params or {}) do
        if not p:match('^F15HMD_[%w_]+$') then errors[#errors+1]='foreign parameter '..p..' on '..e.name end
        params[p]=true
    end
    for _,c in ipairs(e.controllers or {}) do
        local n=allowed_ctrl[c[1]]
        if not n then errors[#errors+1]='unknown controller '..tostring(c[1])..' on '..e.name
        elseif #c~=n then errors[#errors+1]='controller '..c[1]..' arity '..#c..' on '..e.name
        elseif type(c[2])~='number' or c[2]<0 or c[2]>=np then
            errors[#errors+1]='controller '..c[1]..' param index '..tostring(c[2])..' out of range ('..np..') on '..e.name end
        -- World-fixed movers: mrad of angle (GetScale()); the range bar's
        -- head-fixed marks: display mrad, scaled with the page (GetScale() x K).
        local want=e.name:match('^F15HMD_DLZ_') and 0.001*K or 0.001
        if (c[1]=='move_left_right_using_parameter' or c[1]=='move_up_down_using_parameter') and math.abs(c[3]-want)>1e-12 then
            errors[#errors+1]='move multiplier '..tostring(c[3])..' not '..want..' on '..e.name end
        if c[1]=='rotate_using_parameter' and c[3]~=1 then errors[#errors+1]='rotate multiplier on '..e.name end
        if c[1]=='text_using_parameter' and not (e.formats and e.formats[c[3]+1]) then errors[#errors+1]='text controller without format on '..e.name end
    end
    if e.kind=='ceMeshPoly' then
        if e.primitivetype~='triangles' then errors[#errors+1]='primitive on '..e.name end
        if #e.indices%3~=0 then errors[#errors+1]='index count not multiple of 3 on '..e.name end
        for _,ix in ipairs(e.indices) do if ix<0 or ix>=#e.vertices then errors[#errors+1]='index out of range on '..e.name;break end end
        for _,v in ipairs(e.vertices) do max_extent=math.max(max_extent,math.abs(v[1]),math.abs(v[2])) end
        if e.material.kind~='material' then errors[#errors+1]='mesh without material on '..e.name end
        if e.h_clip_relation~=h_clip_relations.NULL or e.additive_alpha~=(H.blend==1) then errors[#errors+1]='clip/alpha on '..e.name end
    elseif e.kind=='ceStringPoly' then
        if e.material.kind~='font' then errors[#errors+1]='string without font on '..e.name end
        if not alignments[e.alignment] then errors[#errors+1]='alignment '..tostring(e.alignment)..' on '..e.name end
        if (e.value==nil)==(e.formats==nil) then errors[#errors+1]='string needs exactly one of value/formats: '..e.name end
        local h=e.stringdefs[1]
        if not (h>0.007*K and h<0.014*K) then errors[#errors+1]='text height '..h..' (internal units) on '..e.name end
        for _,s in ipairs({e.value or '',(e.formats or {})[1] or ''}) do
            for ch in s:gmatch('.') do if ch:byte()>126 or ch:byte()<32 then errors[#errors+1]='non-ASCII text on '..e.name end end
        end
    end
    if e.init_pos then for _,v in ipairs(e.init_pos) do max_extent=math.max(max_extent,math.abs(v)) end end
end
for i=1,math.min(#errors,40) do print('ERROR',errors[i]) end
check('element tree valid ('..#errors..' problems)',#errors==0)
do
    local e=names['F15HMD_CROSS']
    local p=e and e.element_params or {}
    check('line-of-sight cross gated on F15HMD_CROSS and the HUD blanking (F15HMD_BLK, as the data blocks)',
        e and p[1]=='F15HMD_CROSS' and p[2]=='F15HMD_BLK' and e.controllers[2][1]=='parameter_in_range' and e.controllers[2][2]==1
        and e.controllers[2][3]==.5 and e.controllers[2][4]==1.5)
end
check('32 contact slots, 8 shapes each',names['F15HMD_C32'] and names['F15HMD_C32_K4D1'] and names['F15HMD_C1_K1D0'] and not names['F15HMD_C33'])
check(string.format('fixed geometry within 330 x %.2f mrad of the line of sight (DIAG text at the edge; %.0f)',K,max_extent),max_extent<=330*K+1e-6)
-- Size and colour (2.0: green light added to the view as the HUD, {0,255,0} at luminosity 115; no edge; bold characters).
do
    local by={};for _,e in ipairs(ELEMENTS) do by[e.name]=e end
    local hdg,box=by['F15HMD_HDG'],by['F15HMD_HDG_BOX']
    local top=-1e9;for _,v in ipairs(box.vertices) do top=math.max(top,v[2]) end
    check(string.format('size x%.2f: heading digits %.2f mrad (12.5 x K), heading box top %.1f mrad ((118+9.5) x K + half a line)',K,hdg.stringdefs[1]*1000,top),
        math.abs(hdg.stringdefs[1]-0.0125*K)<1e-9 and math.abs(top-((118+9.5)*K+H.stroke*K/2))<0.01)
    local c1,f1=by['F15HMD_HDG_BOX'].material.color,hdg.material.color
    check(string.format('colour: lines %d,%d,%d,%d, characters %d,%d,%d,%d, added light as the HUD',c1[1],c1[2],c1[3],c1[4],f1[1],f1[2],f1[3],f1[4]),
        c1[1]==0 and c1[2]==255 and c1[3]==0 and c1[4]==115 and f1[1]==0 and f1[2]==255 and f1[3]==0 and f1[4]==115
        and by['F15HMD_HDG_BOX'].additive_alpha==true and hdg.additive_alpha==true)
    -- no edge by default (2.0: a dark edge was tried and dropped, as was solid colour); characters twice 0.07 x height apart (bold)
    local edges=0
    for _,e in ipairs(ELEMENTS) do if e.name:match('_OL') then edges=edges+1 end end
    local hx,bx=hdg.init_pos[1],(by['F15HMD_HDG_B'] or {init_pos={0}}).init_pos[1]
    check(string.format('no edge by default (%d edge elements), bold copy %.2f mrad apart',edges,bx-hx),
        edges==0 and math.abs((bx-hx)-0.07*12.5*K)<1e-9 and not by['F15HMD_ROOT_OL'])
    local gated=0
    for _,t in ipairs({'MIN','PI','MAX'}) do
        local e=by['F15HMD_DLZ_'..t]
        if e and e.element_params[1]=='F15HMD_DLZ_V'..t and e.controllers[1][1]=='parameter_in_range' then gated=gated+1 end
    end
    check('range bar ticks each shown only while on the scale (F15HMD_DLZ_VMIN/VPI/VMAX)',gated==3)
end
-- Range bar: inside the data blocks, 34 no-escape pieces gated on RMIN..RTR.
do
    local by={};for _,e in ipairs(ELEMENTS) do by[e.name]=e end
    local root=by['F15HMD_DLZ']
    local ok=root and root.parent_element=='F15HMD_BLOCKS' and root.element_params and root.element_params[1]=='F15HMD_DLZ_V'
    local pieces,gated=0,0
    for i=0,40 do
        local e=by['F15HMD_DLZ_NEZ'..i]
        if e then
            pieces=pieces+1
            local p,c=e.element_params,e.controllers
            local y0,y1=e.vertices[1][2]/K,e.vertices[3][2]/K -- gates are in unscaled mrad
            if p[1]=='F15HMD_DLZ_YMIN' and p[2]=='F15HMD_DLZ_YTR' and math.abs(c[1][4]-(y0+0.01))<1e-9 and math.abs(c[2][3]-(y1-0.01))<1e-9 then gated=gated+1 end
        end
    end
    local need={'F15HMD_ASE_DASH','F15HMD_ASE_SOLID','F15HMD_IAS_BOX','F15HMD_ALT_BOX','F15HMD_ALTK','F15HMD_ALTH','F15HMD_ALTS','F15HMD_AOA_SYM',
        'F15HMD_WVAR_C','F15HMD_GMAX','F15HMD_TOF_PRE','F15HMD_TOF_POST','F15HMD_TOF_NONE','F15HMD_TTA','F15HMD_BULB','F15HMD_BULR',
        'F15HMD_DLZ_M','F15HMD_DLZ_VC','F15HMD_TD_T','F15HMD_TD_TA','F15HMD_TD_TN','F15HMD_TD_SHOOT','F15HMD_C1_T','F15HMD_C1_TA','F15HMD_C1_TN','F15HMD_C32_T'}
    local missing={}
    for _,n in ipairs(need) do if not by[n] then missing[#missing+1]=n end end
    check('F-15E layout elements present (ASE circle, boxes, split altitude, alpha, weapon variant, max G, time lines, bullseye, scale mid label and closure, TD time and shoot cue, contact times)'
        ..(#missing>0 and (' - missing '..table.concat(missing,',')) or ''),#missing==0)
    check(string.format('range bar under the data blocks: scale, 3 ticks, caret, SHOOT, %d/%d no-escape pieces gated on RMIN..RTR',gated,pieces),
        ok and by['F15HMD_DLZ_SCALE'] and by['F15HMD_DLZ_MIN_TICK'] and by['F15HMD_DLZ_PI_TICK'] and by['F15HMD_DLZ_MAX_TICK']
        and by['F15HMD_DLZ_CARET'] and by['F15HMD_DLZ_SHOOT'] and by['F15HMD_DLZ_S'] and pieces==34 and gated==34)
end
-- Edge on request (hmd_user.lua outline > 0): the whole page once more first (names _OL), lines 2 x outline
-- wider, characters four times on the diagonals, in the edge colour; then the symbols.
do
    local saved=ELEMENTS
    local user_path=S.WRITEDIR..'Mods/tech/F15C_DL/hmd_user.lua'
    local kept=S.read(user_path)
    S.write(user_path,'return {blend=0, outline=1.0, outline_alpha=70, edge_r=60, edge_g=255, edge_b=60}\n')
    ELEMENTS={}
    dofile(page_subsets[1])
    if kept then S.write(user_path,kept) else os.remove(user_path) end
    local by={};for _,e in ipairs(ELEMENTS) do by[e.name]=e end
    local first_main,last_ol=nil,0
    for i,e in ipairs(ELEMENTS) do
        if e.name:match('_OL$') then last_ol=i elseif not first_main then first_main=i end
    end
    local box,ob=by['F15HMD_HDG_BOX'],by['F15HMD_HDG_BOX_OL']
    local top,otop=-1e9,-1e9
    for _,v in ipairs(box.vertices) do top=math.max(top,v[2]) end
    for _,v in ipairs(ob and ob.vertices or {}) do otop=math.max(otop,v[2]) end
    local oc=ob and ob.material.color or {-1,-1,-1,-1}
    local o1=by['F15HMD_HDG_1_OL'] or {}
    check(string.format('edge on request: drawn first (%d edge elements, first symbol %d), colour %d,%d,%d,%d, box edge %.2f mrad above the box, heading digits x4',
        last_ol,first_main or -1,oc[1],oc[2],oc[3],oc[4],otop-top),
        first_main and last_ol==first_main-1 and oc[1]==60 and oc[2]==255 and oc[3]==60 and oc[4]==70
        and math.abs(otop-top-1.0*K)<0.01 and by['F15HMD_HDG_4_OL'] and o1.parent_element=='F15HMD_BLOCKS_OL' and by['F15HMD_ROOT_OL'] ~= nil)
    ELEMENTS=saved
end
-- Parameter list for sim_hmd.lua (each one must be written by the device).
local plist={};for p in pairs(params) do plist[#plist+1]=p end;table.sort(plist)
S.write('/tmp/hmd_page_params.txt',table.concat(plist,'\n')..'\n')
for _,l in ipairs(S.logs) do print('LOG',l) end
print(string.format('elements %d (simple %d, mesh %d, string %d) built in %.3fs',#ELEMENTS,counts.ceSimple or 0,counts.ceMeshPoly or 0,counts.ceStringPoly or 0,dt))
for _,e in ipairs(ELEMENTS) do if e.material then e.color=e.material.color;e.font=e.material.kind=='font';e.material=nil end end
S.write(arg[1] or (os.getenv('F15_ROOT') or '..')..'/sim/hmd_elements.json',S.json(ELEMENTS))
os.exit(fail==0 and 0 or 1)
