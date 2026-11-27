-- Builds the indicator with stubbed element API and validates the tree.
-- usage: lua5.1 sim_indicator.lua <out_elements.json>
local S=dofile((os.getenv('F15_ROOT') or '..')..'/tests/stub_common.lua')
local scripts=S.WRITEDIR..'Mods/tech/F15C_DL/Cockpit/Scripts/'
LockOn_Options={script_path=scripts,common_script_path=(os.getenv('F15_ROOT') or '..')..'/tests/stubs/common/'}
-- device_init with the aircraft filter
function get_aircraft_type() return 'MiG-29S' end
creators,indicators=nil,nil
dofile(scripts..'device_init.lua')
assert(creators==nil and indicators==nil,'device_init must ignore other aircraft')
function get_aircraft_type() return 'F-15C' end
dofile(scripts..'device_init.lua')
assert(creators[110][1]=='avLuaDevice' and indicators[1][1]=='ccIndicator' and indicators[1][3]==110)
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
    primitivetype=1,vertices=1,indices=1,material=1,additive_alpha=1,h_clip_relation=1,alignment=1,stringdefs=1,formats=1,value=1}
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
    end
    if e.kind=='ceMeshPoly' then
        if e.primitivetype~='triangles' then errors[#errors+1]='primitive '..tostring(e.primitivetype)..' on '..e.name end
        if #e.indices%3~=0 then errors[#errors+1]='index count not multiple of 3 on '..e.name end
        for _,ix in ipairs(e.indices) do if ix<0 or ix>=#e.vertices then errors[#errors+1]='index out of range on '..e.name;break end end
        if e.material.kind~='material' then errors[#errors+1]='mesh without material on '..e.name end
        if e.h_clip_relation~=h_clip_relations.NULL then errors[#errors+1]='clip relation on '..e.name end
    elseif e.kind=='ceStringPoly' then
        if e.material.kind~='font' then errors[#errors+1]='string without font on '..e.name end
        if not alignments[e.alignment] then errors[#errors+1]='alignment '..tostring(e.alignment)..' on '..e.name end
        if (e.value==nil)==(e.formats==nil) then errors[#errors+1]='string needs exactly one of value/formats: '..e.name end
        if e.value then for ch in e.value:gmatch('.') do if ch:byte()>126 or ch:byte()<32 then errors[#errors+1]='non-ASCII text on '..e.name end end end
    end
end
for _,l in ipairs(S.logs) do print('LOG',l) end
print(string.format('elements %d (simple %d, mesh %d, string %d) built in %.2fs',#ELEMENTS,counts.ceSimple or 0,counts.ceMeshPoly or 0,counts.ceStringPoly or 0,dt))
for i=1,math.min(#errors,40) do print('ERROR',errors[i]) end
print(#errors==0 and 'PASS indicator tree' or ('FAIL '..#errors..' problems'))
-- dump
for _,e in ipairs(ELEMENTS) do if e.material then e.color=e.material.color;e.font=e.material.kind=='font';e.material=nil end end
S.write(arg[1] or (os.getenv('F15_ROOT') or '..')..'/sim/elements.json',S.json(ELEMENTS))
os.exit(#errors==0 and 0 or 1)
