-- Helmet display of the F-15C DL plugin: a HELMET indicator (drawn on the
-- view, centre = line of sight), one page built by Indicator/hmd_page.lua.
dofile(LockOn_Options.common_script_path.."devices_defs.lua")
indicator_type=indicator_types.HELMET
purposes={render_purpose.GENERAL,render_purpose.HUD_ONLY_VIEW}
if render_purpose.HMD_ONLY_VIEW then purposes[#purposes+1]=render_purpose.HMD_ONLY_VIEW end
init_pageID=1
page_subsets={[1]=LockOn_Options.script_path.."Indicator/hmd_page.lua"}
pages={[1]={1}}
