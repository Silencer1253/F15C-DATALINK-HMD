-- Panel model of the plugin (Shapes/): the 20 PACS button boxes, plus the
-- F-15J IEWS display (F-15J IEWS mod by Misuta-T) unless the stock TEWS is
-- selected in the options; the _HUDF models add the HUD filter sheet in front
-- of the HUD glass (option HUD filter, default on; tools/make_hud_filter.py).
local opt=dofile(LockOn_Options.script_path.."options.lua")()
shape_name=(opt.iews==1 and "F15C_DL_IEWS" or "F15C_DL_PACS")..(opt.hudf==1 and "_HUDF" or "")
LoRegisterPanelControls()
need_to_be_closed=true
