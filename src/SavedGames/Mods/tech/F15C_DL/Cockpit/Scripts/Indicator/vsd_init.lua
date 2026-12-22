-- VSD (2.0): the housing over FC3's upper-left radar display, drawn after the
-- post effects like the PACS page. Option 1: a frame round FC3's own picture
-- (the datalink layer is Indicator/vsd_dl_init.lua). Option 2: the plugin's
-- own radar display, shown while the radar picture is exported (F15VSD_ON);
-- otherwise FC3's own VSD stays visible.
dofile(LockOn_Options.common_script_path.."devices_defs.lua")
indicator_type=indicator_types.COMMON
purposes={render_purpose.GENERAL_AFTER_POSTEFFECTS}
init_pageID=1
page_subsets={[1]=LockOn_Options.script_path.."Indicator/vsd_page.lua"}
pages={[1]={1}}
