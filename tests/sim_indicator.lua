-- Builds the indicator with stubbed element API and validates the tree.
-- usage: lua5.1 sim_indicator.lua <out_elements.json>
local S=dofile((os.getenv('F15_ROOT') or '..')..'/tests/stub_common.lua')
local scripts=S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/'
LockOn_Options={script_path=scripts,common_script_path=(os.getenv('F15_ROOT') or '..')..'/tests/stubs/common/'}
-- device_init with the aircraft filter
function get_aircraft_type() return 'MiG-29S' end
creators,indicators,MainPanel=nil,nil,nil
dofile(scripts..'device_init.lua')
assert(creators==nil and indicators==nil and MainPanel==nil,'device_init must ignore other aircraft')
function get_aircraft_type() return 'F-15C' end
dofile(scripts..'device_init.lua')
assert(creators[110][1]=='avLuaDevice' and indicators[1][1]=='ccIndicator' and indicators[1][3]==110)
-- 2.0: plugin panel model and the IEWS display (option on by default)
assert(MainPanel and MainPanel[1]=='ccMainPanel' and MainPanel[2]==scripts..'mainpanel_init.lua','MainPanel')
assert(creators[112] and creators[112][2]==scripts..'Systems/iews_device.lua','IEWS device')
local function find_indicator(file) for _,v in ipairs(indicators) do if v[2]==scripts..'Indicator/'..file then return v end end end
local iews_ind=find_indicator('iews_init.lua')
assert(iews_ind and iews_ind[3]==112 and iews_ind[4][1][1]=='TEWS-PLASHKA-CENTER','IEWS indicator on the TEWS connectors')
local vsd_ind=find_indicator('vsd_init.lua')
assert(vsd_ind and vsd_ind[3]==110 and vsd_ind[4]==nil,'VSD indicator (device 110, own pose)')
local vdl_ind=find_indicator('vsd_dl_init.lua')
assert(vdl_ind and vdl_ind[3]==110 and vdl_ind[4]==nil,'VSD datalink layer (option 1, default; device 110, own pose: no connector list)')
-- VSD option (Config/options.lua, options.plugins.F15C_DL.f15dl_vsd)
local function set_vsd_option(v)
    local path=S.WRITEDIR..'Config/options.lua'
    if v==nil then os.remove(path) return end
    local f=assert(io.open(path,'w'))
    f:write('options = {\n\t["plugins"] = {\n\t\t["F15C_DL"] = {\n\t\t\t["f15dl_vsd"] = '..v..',\n\t\t},\n\t},\n}\n')
    f:close()
end
for _,case in ipairs({{2,true,false},{0,false,false},{1,true,true}}) do
    set_vsd_option(case[1])
    indicators=nil;dofile(scripts..'device_init.lua')
    assert((find_indicator('vsd_init.lua')~=nil)==case[2] and (find_indicator('vsd_dl_init.lua')~=nil)==case[3],'VSD option '..case[1])
end
set_vsd_option(nil)
print('PASS VSD option 0 / 1 / 2 indicators')
function LoRegisterPanelControls() end
shape_name=nil
dofile(scripts..'mainpanel_init.lua')
assert(shape_name=='F15C_DL_IEWS_HUDF','panel model '..tostring(shape_name))
-- HUD filter option (f15dl_hudf, default on) and the right display option pick the panel model
local function set_options(fields)
    local f=assert(io.open(S.WRITEDIR..'Config/options.lua','w'))
    f:write('options = {\n\t["plugins"] = {\n\t\t["F15C_DL"] = {\n')
    for k,v in pairs(fields) do f:write('\t\t\t["'..k..'"] = '..v..',\n') end
    f:write('\t\t},\n\t},\n}\n');f:close()
end
for _,case in ipairs({{{f15dl_hudf=0},'F15C_DL_IEWS'},{{f15dl_iews=0},'F15C_DL_PACS_HUDF'},{{f15dl_iews=0,f15dl_hudf=0},'F15C_DL_PACS'}}) do
    set_options(case[1]);shape_name=nil;dofile(scripts..'mainpanel_init.lua')
    assert(shape_name==case[2],'panel model '..tostring(shape_name)..' for '..case[2])
end
os.remove(S.WRITEDIR..'Config/options.lua')
for _,name in ipairs({'F15C_DL_IEWS','F15C_DL_IEWS_HUDF','F15C_DL_PACS','F15C_DL_PACS_HUDF'}) do
    assert(io.open(S.WRITEDIR..'Mods/tech/F15C_DL/Shapes/'..name..'.edm','rb'),'model '..name..'.edm in the package')
end
-- every option of optionsDb.lua has its combo list on the options page
do
    local db=S.read(S.WRITEDIR..'Mods/tech/F15C_DL/Options/optionsDb.lua')
    local dlg=S.read(S.WRITEDIR..'Mods/tech/F15C_DL/Options/options.dlg')
    local n=0
    for key in db:gmatch('\n%s*(f15dl_[%w_]+)%s*=%s*DbOption') do
        assert(dlg:find('["'..key..'ComboList"]',1,true) and dlg:find('["'..key..'Label"]',1,true),'options page lacks '..key);n=n+1
    end
    assert(n==4,'options '..n)
end
print('PASS panel model by option (IEWS / PACS, HUD filter on / off), 4 models packaged, options page has the 4 options')
elements=nil
dofile(scripts..'clickabledata.lua')
local pacs,rmfd=0,0
for k,v in pairs(elements) do
    if k:match('^PACS%-button%-%d+$') then pacs=pacs+1;assert(v.action[1]==32449+tonumber(k:match('%d+$')) and v.device==110) end
    if k:match('^RMFD%-button%-%d+$') then rmfd=rmfd+1;assert(v.action[1]==32479+tonumber(k:match('%d+$')) and v.device==112) end
end
assert(pacs==20 and rmfd==20,'clickables '..pacs..' '..rmfd)
print('PASS device_init / panel model / 40 clickable buttons')
-- indicator init
dofile(scripts..'Indicator/mpcd_init.lua')
assert(indicator_type==indicator_types.COMMON and purposes[1]==render_purpose.GENERAL_AFTER_POSTEFFECTS)
assert(page_subsets[1]==scripts..'Indicator/mpcd_page.lua')
-- page build
ELEMENTS={}
local t0=os.clock()
dofile(page_subsets[1])
local dt=os.clock()-t0
-- validation
local names,errors={},{}
local allowed_props={kind=1,name=1,parent_element=1,collimated=1,init_pos=1,init_rot=1,element_params=1,controllers=1,
    primitivetype=1,vertices=1,indices=1,material=1,additive_alpha=1,h_clip_relation=1,alignment=1,stringdefs=1,formats=1,value=1,
    level=1,blend_mode=1,change_opacity=1,tex_coords=1,use_mipfilter=1}
local allowed_ctrl={parameter_in_range=4,move_left_right_using_parameter=3,move_up_down_using_parameter=3,
    rotate_using_parameter=3,text_using_parameter=3,set_origin_to_cockpit_shape=1}
local alignments={LeftCenter=1,CenterCenter=1,RightCenter=1}
local counts={}
for i,e in ipairs(ELEMENTS) do
    counts[e.kind]=(counts[e.kind] or 0)+1
    if not e.name then errors[#errors+1]='element '..i..' has no name' end
    if names[e.name] then errors[#errors+1]='duplicate name '..tostring(e.name) end
    if e.parent_element and not names[e.parent_element] then errors[#errors+1]='parent not yet defined: '..tostring(e.parent_element)..' for '..e.name end
    names[e.name]=e
    for k,_ in pairs(e) do if not allowed_props[k] then errors[#errors+1]='unexpected property '..k..' on '..e.name end end
    if e.collimated~=false then errors[#errors+1]='collimated not false on '..e.name end
    local np=e.element_params and #e.element_params or 0
    for _,c in ipairs(e.controllers or {}) do
        local n=allowed_ctrl[c[1]]
        if not n then errors[#errors+1]='unknown controller '..tostring(c[1])..' on '..e.name
        elseif #c~=n then errors[#errors+1]='controller '..c[1]..' arity '..#c..' on '..e.name
        elseif c[1]~='set_origin_to_cockpit_shape' and (type(c[2])~='number' or c[2]<0 or c[2]>=np) then
            errors[#errors+1]='controller '..c[1]..' param index '..tostring(c[2])..' out of range ('..np..') on '..e.name end
        if c[1]=='text_using_parameter' and not (e.formats and e.formats[c[3]+1]) then errors[#errors+1]='text controller without format on '..e.name end
        if c[1]=='text_using_parameter' and e.formats and e.formats[c[3]+1] and e.formats[c[3]+1]:find('%%s') then errors[#errors+1]='string format (crashes on a number) on '..e.name end
    end
    if e.h_clip_relation~=nil and e.h_clip_relation~=h_clip_relations.NULL and type(e.level)~='number' then
        errors[#errors+1]='clip relation without level on '..e.name end
    if e.kind=='ceMeshPoly' or e.kind=='ceTexPoly' then
        if e.kind=='ceMeshPoly' and e.primitivetype~='triangles' then errors[#errors+1]='primitive '..tostring(e.primitivetype)..' on '..e.name end
        if #e.indices%3~=0 then errors[#errors+1]='index count not multiple of 3 on '..e.name end
        for _,ix in ipairs(e.indices) do if ix<0 or ix>=#e.vertices then errors[#errors+1]='index out of range on '..e.name;break end end
        if e.material.kind~='material' then errors[#errors+1]='mesh without material on '..e.name end
        if e.h_clip_relation==nil then errors[#errors+1]='no clip relation on '..e.name end
        if e.kind=='ceTexPoly' and not (e.tex_coords and #e.tex_coords==#e.vertices and e.material.texture) then
            errors[#errors+1]='textured polygon without texture / coordinates: '..e.name end
        if e.blend_mode==blend_mode.IBM_NO_WRITECOLOR and e.h_clip_relation==h_clip_relations.NULL then
            errors[#errors+1]='invisible mesh that writes no stencil: '..e.name end
    elseif e.kind=='ceStringPoly' then
        if e.material.kind~='font' then errors[#errors+1]='string without font on '..e.name end
        if not alignments[e.alignment] then errors[#errors+1]='alignment '..tostring(e.alignment)..' on '..e.name end
        if (e.value==nil)==(e.formats==nil) then errors[#errors+1]='string needs exactly one of value/formats: '..e.name end
        if e.value then for ch in e.value:gmatch('.') do if ch:byte()>126 or ch:byte()<32 then errors[#errors+1]='non-ASCII text on '..e.name end end end
    end
end
for _,l in ipairs(S.logs) do print('LOG',l) end
local tex=counts.ceTexPoly or 0
print(string.format('elements %d (simple %d, mesh %d, string %d, map tiles %d) built in %.2fs',#ELEMENTS,counts.ceSimple or 0,counts.ceMeshPoly or 0,counts.ceStringPoly or 0,tex,dt))
for i=1,math.min(#errors,40) do print('ERROR',errors[i]) end
print(#errors==0 and 'PASS indicator tree' or ('FAIL '..#errors..' problems'))
-- 2.0: PACS text scale (config pacs_text): format text scaled, DIAG / CAL pages at the base size
do
    local by={}
    for _,e in ipairs(ELEMENTS) do by[e.name]=e end
    local id,diag,leg=by['F15DL_TGT_ID_2_1'],by['F15DL_DIAG_TITLE_1'],by['F15DL_LEG_FMT1_1']
    assert(id and diag and leg,'text elements for the scale check')
    local cfg=dofile(scripts..'config.lua')
    local r=id.stringdefs[1]/diag.stringdefs[1]
    assert(math.abs(r-0.052*cfg.pacs_text/0.058)<1e-6,'SIT text scaled by pacs_text against the DIAG title: '..r)
    assert(math.abs(leg.stringdefs[1]/diag.stringdefs[1]-0.046*cfg.pacs_text/0.058)<1e-6,'format legend scaled')
    print(string.format('PASS PACS text scale x%.2f (DIAG / CAL at x1)',cfg.pacs_text))
    -- ARMT (2.0): the FC3 MPCD page 1:1 - its own legends at a fixed size,
    -- no format row, stations placed in FC3's export order, the planform in
    -- the F15 DL 1.2 line colour
    for _,n in ipairs({'MODE','S','SIT','NML','AG','SCAN','COOL','MENU','CMD','GLOBAL','GUN2','GUN3'}) do
        local e=by['F15DL_ARMT_'..n..'_1']
        assert(e and math.abs(e.stringdefs[1]/diag.stringdefs[1]-0.100/0.058)<1e-6,'ARMT legend '..n..' at the figure size')
    end
    local fmt=false
    for i,pname in ipairs(leg.element_params or {}) do
        local c=leg.controllers[i]
        if pname=='F15DL_FMT' and c[3]==1.9 and c[4]==3.1 then fmt=true end
    end
    assert(fmt,'format row (ARMT / SIT / TSD) hidden on the ARMT format')
    local function at(i) local e=by['F15DL_A'..i..'_S2_1'];assert(e,'RDY text of station '..i);return e.init_pos[1],e.init_pos[2] end
    local x1,y1=at(1);local x2,y2=at(2);local x5=at(5);local x6=at(6)
    local x7,y7=at(7);local x8,y8=at(8);local x9,y9=at(9);local x10,y10=at(10)
    assert(x1<x5 and x5<0 and x6>0 and x2>x6 and y1==y2,'wing rails: 1 / 2 outboard, 5 / 6 inboard, left / right')
    assert(y8>y1 and y9>y1 and y7<y1 and y10<y1 and x7<0 and x9<0 and x8>0 and x10>0,'fuselage: 7 left aft, 8 right fwd, 9 left fwd, 10 right aft')
    assert(not by['F15DL_A3_S2_1'] and not by['F15DL_A11_S2_1'] and by['F15DL_ARMT_FUEL11_1'] and by['F15DL_ARMT_PYLON3_1'],'tank stations on the top row')
    local dots=by['F15DL_ARMT_OUTLINE']
    assert(dots and #dots.indices/6>150,'dotted planform')
    local col=dots.material and dots.material.color
    assert(col and col[1]==0 and col[2]==235 and col[3]==255,'planform in the 1.2 line colour (0, 235, 255)')
    local box=by['F15DL_A1_RDY_BOX']
    assert(box and box.material and box.material.color[1]>200,'RDY box stays white')
    print(string.format('PASS ARMT page as the FC3 MPCD figure (legends, station places, %d cyan outline dots)',#dots.indices/6))
end
-- dump
local function dump(list,path)
    for _,e in ipairs(list) do if e.material then e.color=e.material.color;e.font=e.material.kind=='font';e.texture=e.material.texture;e.material=nil end end
    S.write(path,S.json(list))
end
dump(ELEMENTS,arg[1] or (os.getenv('F15_ROOT') or '..')..'/sim/elements.json')

-- IEWS display (2.0): build and validate the same way.
dofile(scripts..'Indicator/iews_init.lua')
assert(indicator_type==indicator_types.COMMON and purposes[1]==render_purpose.GENERAL and page_subsets[1]==scripts..'Indicator/iews_page.lua')
local mpcd=ELEMENTS
ELEMENTS={}
dofile(page_subsets[1])
local before=#errors
names,counts={},{}
for i,e in ipairs(ELEMENTS) do
    counts[e.kind]=(counts[e.kind] or 0)+1
    if names[e.name] then errors[#errors+1]='IEWS duplicate name '..tostring(e.name) end
    if e.parent_element and not names[e.parent_element] then errors[#errors+1]='IEWS parent not yet defined: '..tostring(e.parent_element) end
    names[e.name]=e
    for k,_ in pairs(e) do if not allowed_props[k] then errors[#errors+1]='IEWS unexpected property '..k..' on '..e.name end end
    local np=e.element_params and #e.element_params or 0
    for _,c in ipairs(e.controllers or {}) do
        local n=allowed_ctrl[c[1]]
        if not n or #c~=n or (c[1]~='set_origin_to_cockpit_shape' and (c[2]<0 or c[2]>=np)) then errors[#errors+1]='IEWS controller '..tostring(c[1])..' on '..e.name end
    end
    if e.h_clip_relation~=nil and e.h_clip_relation~=h_clip_relations.NULL and type(e.level)~='number' then errors[#errors+1]='IEWS clip without level on '..e.name end
    if e.kind=='ceStringPoly' and (e.value==nil)==(e.formats==nil) then errors[#errors+1]='IEWS string value/formats: '..e.name end
    if e.formats then for _,f in ipairs(e.formats) do if f:find('%%s') then errors[#errors+1]='IEWS string format (crashes on a number) on '..e.name end end end
end
print(string.format('IEWS elements %d (simple %d, mesh %d, string %d)',#ELEMENTS,counts.ceSimple or 0,counts.ceMeshPoly or 0,counts.ceStringPoly or 0))
for i=before+1,math.min(#errors,before+20) do print('ERROR',errors[i]) end
print(#errors==before and 'PASS IEWS indicator tree' or ('FAIL '..(#errors-before)..' IEWS problems'))
dump(ELEMENTS,(arg[1] or (os.getenv('F15_ROOT') or '..')..'/sim/elements.json'):gsub('elements%.json$','iews_elements.json'))

-- VSD (2.0): the full checks of the MPCD page, plus the cover textures, for
-- option 1 (frame round FC3's picture + the datalink layer on FC3's viewport)
-- and option 2 (the plugin's own display).
local function check_vsd(label,page,out)
    ELEMENTS={}
    local log_mark=#S.logs
    dofile(page)
    before=#errors
    names,counts={},{}
    for i,e in ipairs(ELEMENTS) do
        counts[e.kind]=(counts[e.kind] or 0)+1
        if not e.name or names[e.name] then errors[#errors+1]=label..' duplicate / missing name '..tostring(e.name) end
        if e.parent_element and not names[e.parent_element] then errors[#errors+1]=label..' parent not yet defined: '..tostring(e.parent_element)..' for '..tostring(e.name) end
        names[e.name or i]=e
        for k,_ in pairs(e) do if not allowed_props[k] then errors[#errors+1]=label..' unexpected property '..k..' on '..e.name end end
        if e.collimated~=false then errors[#errors+1]=label..' collimated not false on '..e.name end
        local np=e.element_params and #e.element_params or 0
        for _,c in ipairs(e.controllers or {}) do
            local n=allowed_ctrl[c[1]]
            if not n or #c~=n or (c[1]~='set_origin_to_cockpit_shape' and (type(c[2])~='number' or c[2]<0 or c[2]>=np)) then errors[#errors+1]=label..' controller '..tostring(c[1])..' on '..e.name end
            if c[1]=='text_using_parameter' and not (e.formats and e.formats[c[3]+1]) then errors[#errors+1]=label..' text controller without format on '..e.name end
        end
        if e.h_clip_relation~=nil and e.h_clip_relation~=h_clip_relations.NULL and type(e.level)~='number' then errors[#errors+1]=label..' clip without level on '..e.name end
        if e.kind=='ceMeshPoly' or e.kind=='ceTexPoly' then
            if #e.indices%3~=0 then errors[#errors+1]=label..' index count on '..e.name end
            for _,ix in ipairs(e.indices) do if ix<0 or ix>=#e.vertices then errors[#errors+1]=label..' index out of range on '..e.name;break end end
            if e.h_clip_relation==nil then errors[#errors+1]=label..' no clip relation on '..e.name end
            if e.kind=='ceTexPoly' then
                local tex=e.material.texture
                local f=type(tex)=='string' and io.open(tex,'rb')
                if f then f:close() end
                if not (e.tex_coords and #e.tex_coords==#e.vertices and f) then errors[#errors+1]=label..' cover texture missing: '..tostring(tex) end
            end
        elseif e.kind=='ceStringPoly' then
            if not alignments[e.alignment] then errors[#errors+1]=label..' alignment on '..e.name end
            if (e.value==nil)==(e.formats==nil) then errors[#errors+1]=label..' string value/formats: '..e.name end
            if e.formats then for _,f in ipairs(e.formats) do if f:find('%%s') then errors[#errors+1]=label..' string format (crashes on a number) on '..e.name end end end
            if e.value then for ch in e.value:gmatch('.') do if ch:byte()>126 or ch:byte()<32 then errors[#errors+1]=label..' non-ASCII text on '..e.name end end end
        end
    end
    for i=log_mark+1,#S.logs do print('LOG',S.logs[i]) end
    print(string.format(label..' elements %d (simple %d, mesh %d, string %d, textured %d)',#ELEMENTS,counts.ceSimple or 0,counts.ceMeshPoly or 0,counts.ceStringPoly or 0,counts.ceTexPoly or 0))
    for i=before+1,math.min(#errors,before+20) do print('ERROR',errors[i]) end
    print(#errors==before and ('PASS '..label..' indicator tree') or ('FAIL '..(#errors-before)..' '..label..' problems'))
    dump(ELEMENTS,(arg[1] or (os.getenv('F15_ROOT') or '..')..'/sim/elements.json'):gsub('elements%.json$',out))
    return ELEMENTS
end
dofile(scripts..'Indicator/vsd_init.lua')
assert(indicator_type==indicator_types.COMMON and purposes[1]==render_purpose.GENERAL_AFTER_POSTEFFECTS and page_subsets[1]==scripts..'Indicator/vsd_page.lua')
local frame=check_vsd('VSD frame',page_subsets[1],'vsd_frame_elements.json')
assert(#frame==3 and frame[3].kind=='ceTexPoly' and frame[3].texture:find('F15C_DL_VSD_FRAME.tga',1,true)
    and frame[3].h_clip_relation==h_clip_relations.NULL and frame[3].element_params==nil,'option 1: the frame only, always shown')
dofile(scripts..'Indicator/vsd_dl_init.lua')
assert(indicator_type==indicator_types.COMMON and purposes[1]==render_purpose.GENERAL_AFTER_POSTEFFECTS and page_subsets[1]==scripts..'Indicator/vsd_dl_page.lua')
local dl=check_vsd('VSD datalink layer',page_subsets[1],'vsd_dl_elements.json')
do
    local mask,clear,clipped=nil,nil,0
    for _,e in ipairs(dl) do
        if e.name=='F15VDL_BOX_MASK' then mask=e elseif e.name=='F15VDL_BOX_CLEAR' then clear=e end
        if e.h_clip_relation==h_clip_relations.COMPARE then assert(e.level==6);clipped=clipped+1 end
    end
    assert(mask and mask.h_clip_relation==h_clip_relations.REWRITE_LEVEL and mask.level==6 and clear and clear.level==0,'datalink layer stencil')
    local hb=mask.vertices[2][1]
    assert(math.abs(hb-0.0408*(0.879/0.875))<0.0002,'datalink box '..hb)
    assert(clipped>200,'datalink symbols clipped to the box')
    -- pose: the cockpit-shape origin, then FC3's RADAR-PLASHKA plane (from the FC3 cockpit model), 0.6 mm in front
    local by={};for _,e in ipairs(dl) do by[e.name]=e end
    local o,a=by.F15VDL_ORIGIN,by.F15VDL_ANCHOR
    assert(o and o.controllers and o.controllers[1][1]=='set_origin_to_cockpit_shape' and a and a.parent_element=='F15VDL_ORIGIN','datalink layer pose chain')
    local p=a.init_pos
    assert(math.abs(p[1]+0.1446)<1e-6 and math.abs(p[2]+0.3468)<1e-6 and math.abs(p[3]-0.7490)<1e-6 and a.init_rot[3]==0,
        string.format('datalink layer on the RADAR-PLASHKA plane: %.4f %.4f %.4f',p[1],p[2],p[3]))
    assert(by.F15VDL_ROOT.parent_element=='F15VDL_ANCHOR' and by.F15VDL.parent_element=='F15VDL_ROOT')
end
set_vsd_option(2)
dofile(scripts..'Indicator/vsd_init.lua')
check_vsd('VSD',page_subsets[1],'vsd_elements.json')
set_vsd_option(nil)
os.exit(#errors==0 and 0 or 1)
