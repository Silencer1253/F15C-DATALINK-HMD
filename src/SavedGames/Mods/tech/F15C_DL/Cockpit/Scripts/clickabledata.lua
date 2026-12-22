-- Clickable display buttons. The boxes are connectors in the plugin's panel
-- model: PACS-button-1..20 (F-15E numbering: 1-5 left rail top to bottom,
-- 6-10 bottom row left to right, 11-15 right rail bottom to top, 16-20 top
-- row right to left) and, with the IEWS display, RMFD-button-1..20.
dofile(LockOn_Options.script_path.."devices.lua")
local CMD=dofile(LockOn_Options.script_path.."commands.lua")
local opt=dofile(LockOn_Options.script_path.."options.lua")()
cursor_mode={CUMODE_CLICKABLE=0,CUMODE_CLICKABLE_AND_CAMERA=1,CUMODE_CAMERA=2}
clickable_mode_initial_status=cursor_mode.CUMODE_CLICKABLE
use_pointer_name=true
local BTN=(type(class_type)=="table" and class_type.BTN) or 1
local function button(hint,device,command,arg)
    return {class={BTN},hint=hint,device=device,action={command},stop_action={},arg={arg},
        arg_value={1},arg_lim={{0,1}},updatable=true,use_release_message={false}}
end
elements={}
for n=1,20 do
    elements["PACS-button-"..n]=button("PACS "..n,devices.F15DL,CMD.PB+n,1100+n)
end
if opt.iews==1 then
    for n=1,20 do
        elements["RMFD-button-"..n]=button("IEWS "..n,devices.F15IEWS,CMD.RB+n,1000+n)
    end
end
