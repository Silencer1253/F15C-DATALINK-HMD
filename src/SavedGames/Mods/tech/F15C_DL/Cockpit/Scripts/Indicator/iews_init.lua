-- Right display (2.0): drawn on the TEWS-PLASHKA connectors like the F-15J
-- IEWS mod, in the normal render pass (the IEWS panel model frames it).
dofile(LockOn_Options.common_script_path.."devices_defs.lua")
indicator_type=indicator_types.COMMON
purposes={render_purpose.GENERAL}
init_pageID=1
page_subsets={[1]=LockOn_Options.script_path.."Indicator/iews_page.lua"}
pages={[1]={1}}
