-- Helmet display of the F-15C DL plugin: a HELMET indicator (drawn on the
-- view, centre = line of sight), one page built by Indicator/hmd_page.lua.
dofile(LockOn_Options.common_script_path.."devices_defs.lua")
indicator_type=indicator_types.HELMET
-- Drawn after the post effects (as ED's A-10C II Scorpion HMCS) and listed
-- last in device_init.lua, so the plugin's VSD frame / datalink layer and the
-- PACS page, also drawn after the post effects, do not cover it.
-- hmd_user.lua after_posteffects = 0: the 1.x general pass.
local base=LockOn_Options.script_path
local H=dofile(base.."hmd_settings.lua")(base,base.."../../")
if H.after_posteffects==1 and render_purpose.GENERAL_AFTER_POSTEFFECTS then
    purposes={render_purpose.GENERAL_AFTER_POSTEFFECTS}
    if render_purpose.HUD_ONLY_VIEW_AFTER_POSTEFFECTS then purposes[2]=render_purpose.HUD_ONLY_VIEW_AFTER_POSTEFFECTS end
else
    purposes={render_purpose.GENERAL,render_purpose.HUD_ONLY_VIEW}
end
if render_purpose.HMD_ONLY_VIEW then purposes[#purposes+1]=render_purpose.HMD_ONLY_VIEW end
init_pageID=1
page_subsets={[1]=LockOn_Options.script_path.."Indicator/hmd_page.lua"}
pages={[1]={1}}
