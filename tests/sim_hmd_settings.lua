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
check(string.format('defaults: size x%.2f, F-16C green %d,%d,%d, lines %d, characters %d, range bar scale from the radar (%d)',
    H.scale,H.color[1],H.color[2],H.color[3],H.color[4],H.text_color[4],H.dlz_scale_mode),
    H.scale==1.3 and H.color[1]==2 and H.color[2]==255 and H.color[3]==20 and H.color[4]==385
    and H.text_color[1]==2 and H.text_color[2]==255 and H.text_color[3]==20 and H.text_color[4]==255 and H.dlz_scale_mode==1 and #H.user_fields==0)

write('return {scale=1.6, brightness=300.4, text_brightness=999, color_r=40, color_g=200.6, dlz_scale_mode=0, stroke=2.2}\n')
H=load(scripts,dir)
check(string.format('hmd_user.lua: size %.2f, colour %d,%d,%d / %d / %d, scale mode %d, stroke %.1f (rounded, clamped)',
    H.scale,H.color[1],H.color[2],H.color[3],H.color[4],H.text_color[4],H.dlz_scale_mode,H.stroke),
    H.scale==1.6 and H.color[1]==40 and H.color[2]==201 and H.color[3]==20 and H.color[4]==300 and H.text_color[4]==600
    and H.text_color[2]==201 and H.dlz_scale_mode==0 and H.stroke==2.2 and #H.user_fields==7)

write('return {scale=9, color_g=-5, brightness=0}\n')
H=load(scripts,dir)
check(string.format('out of range: clamped (size %.1f, green %d, brightness %d)',H.scale,H.color[2],H.color[4]),
    H.scale==2.5 and H.color[2]==0 and H.color[4]==40)

write('return {scale="big", color={1,2,3}, version="9", bias_x=4}\n')
H=load(scripts,dir)
check('non-numbers and unknown fields ignored',H.scale==1.3 and H.color[2]==255 and H.version~="9" and H.bias_x==4 and #H.user_fields==1)

write('os.remove("'..dir..'canary") return {scale=2}\n')
local f=io.open(dir..'canary','w');f:write('x');f:close()
H=load(scripts,dir)
local canary=io.open(dir..'canary','r');if canary then canary:close() end
check('code in the file is not run (no os in its environment): file ignored, defaults kept',canary~=nil and H.scale==1.3 and #H.user_fields==0)
os.exit(fail==0 and 0 or 1)
