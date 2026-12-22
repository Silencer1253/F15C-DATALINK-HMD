-- VSD datalink layer (2.0, option 1): drawn on FC3's own VSD, on the plane FC3
-- draws its radar picture on (pose set in the page from the FC3 cockpit model),
-- after the post effects so it lies over FC3's picture. Parameters from device
-- 110 (Systems/vsd_layer.lua).
dofile(LockOn_Options.common_script_path.."devices_defs.lua")
indicator_type=indicator_types.COMMON
purposes={render_purpose.GENERAL_AFTER_POSTEFFECTS}
init_pageID=1
page_subsets={[1]=LockOn_Options.script_path.."Indicator/vsd_dl_page.lua"}
pages={[1]={1}}
