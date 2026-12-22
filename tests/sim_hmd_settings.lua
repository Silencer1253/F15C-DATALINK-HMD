-- hmd_settings.lua: defaults and the optional hmd_user.lua (read as data).
-- usage: lua5.1 sim_hmd_settings.lua
local root=(os.getenv('F15_ROOT') or '..')
local scripts=root..'/src/SavedGames/Mods/tech/F15C_DL/Cockpit/Scripts/'
local fail=0
local function check(name,cond) print((cond and 'PASS ' or 'FAIL ')..name);if not cond then fail=fail+1 end end
local dir='/tmp/f15_hmd_settings/'
os.execute('rm -rf '..dir..' && mkdir -p '..dir)
local function write(text) local f=assert(io.open(dir..'hmd_user.lua','w'));f:write(text);f:close() end
local load=dofile(scripts..'hmd_settings.lua')

local H=load(scripts,dir)
check(string.format('defaults: size x%.2f, green light as the HUD %d,%d,%d (lines %d, characters %d), no edge (%.1f mrad, opacity %d if set), bold %.2f, range bar scale from the radar (%d)',
    H.scale,H.color[1],H.color[2],H.color[3],H.color[4],H.text_color[4],H.outline,H.outline_color[4],H.bold,H.dlz_scale_mode),
    H.scale==1.5 and H.stroke==2.4 and H.color[1]==0 and H.color[2]==255 and H.color[3]==0 and H.color[4]==115
    and H.text_color[1]==0 and H.text_color[2]==255 and H.text_color[3]==0 and H.text_color[4]==115 and H.blend==1
    and H.outline==0 and H.outline_color[1]==0 and H.outline_color[2]==25 and H.outline_color[4]==170 and H.bold==0.07 and H.dlz_scale_mode==1 and #H.user_fields==0)

write('return {scale=1.6, brightness=300.4, text_brightness=999, color_r=40, color_g=200.6, dlz_scale_mode=0, stroke=2.2}\n')
H=load(scripts,dir)
check(string.format('hmd_user.lua: size %.2f, colour %d,%d,%d / %d / %d, scale mode %d, stroke %.1f (rounded, clamped)',
    H.scale,H.color[1],H.color[2],H.color[3],H.color[4],H.text_color[4],H.dlz_scale_mode,H.stroke),
    H.scale==1.6 and H.color[1]==40 and H.color[2]==201 and H.color[3]==0 and H.color[4]==300 and H.text_color[4]==600
    and H.text_color[2]==201 and H.dlz_scale_mode==0 and H.stroke==2.2 and #H.user_fields==7)

write('return {outline=1.3, outline_alpha=70, edge_r=60, edge_g=255.4, edge_b=60}\n')
H=load(scripts,dir)
check(string.format('edge on request: %.1f mrad, colour %d,%d,%d,%d (a green glow)',H.outline,H.outline_color[1],H.outline_color[2],H.outline_color[3],H.outline_color[4]),
    H.outline==1.3 and H.outline_color[1]==60 and H.outline_color[2]==255 and H.outline_color[3]==60 and H.outline_color[4]==70)

write('return {blend=0, opacity=120.4}\n')
H=load(scripts,dir)
check(string.format('opacity %d for lines and characters (blend 0)',H.color[4]),H.color[4]==120 and H.text_color[4]==120)

write('return {blend=1, brightness=300, text_brightness=999, outline=9, outline_alpha=300.2, bold=-1}\n')
H=load(scripts,dir)
check(string.format('blend 1 (additive as 1.x): luminosity %d / %d kept above 255; edge %.0f / %d and bold %.1f clamped',
    H.color[4],H.text_color[4],H.outline,H.outline_color[4],H.bold),
    H.blend==1 and H.color[4]==300 and H.text_color[4]==600 and H.outline==3 and H.outline_color[4]==255 and H.bold==0)

write('return {scale=9, color_g=-5, brightness=0}\n')
H=load(scripts,dir)
check(string.format('out of range: clamped (size %.1f, green %d, brightness %d)',H.scale,H.color[2],H.brightness),
    H.scale==2.5 and H.color[2]==0 and H.brightness==40)

write('return {scale="big", color={1,2,3}, version="9", bias_x=4}\n')
H=load(scripts,dir)
check('non-numbers and unknown fields ignored',H.scale==1.5 and H.color[2]==255 and H.version~="9" and H.bias_x==4 and #H.user_fields==1)

write('os.remove("'..dir..'canary") return {scale=2}\n')
local f=io.open(dir..'canary','w');f:write('x');f:close()
H=load(scripts,dir)
local canary=io.open(dir..'canary','r');if canary then canary:close() end
check('code in the file is not run (no os in its environment): file ignored, defaults kept',canary~=nil and H.scale==1.5 and #H.user_fields==0)
os.exit(fail==0 and 0 or 1)
