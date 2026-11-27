-- HMD settings, shared by the HMD device and the helmet page. Angles are in
-- degrees, display positions in milliradians (mrad) from the line of sight
-- (x right, y up). Any numeric field can be overridden without editing this
-- file: create Saved Games/DCS/Mods/tech/F15C_DL/hmd_user.lua returning a
-- table, e.g.  return {bias_y=-3, contact_fov=12}
-- (read as data: code in that file is not run).
return {
    version = "0.9.12",
    contact_fov = 15,        -- contacts and the TD box show within this angle of the LOS
    contact_slots = 32,      -- drawn at most, nearest first
    ranges = {10, 20, 40, 80}, -- HMD range, NM (flight, TWS and the locked target: any range)
    default_range = 4,       -- 80 NM
    hud_center_down = 4,     -- HUD centre below the aircraft nose line, degrees
    hud_radius = 11,         -- LOS within this angle of the HUD centre = looking through the HUD
    hud_td_radius = 9.5,     -- locked target this close to the HUD centre: the HUD draws its TD box
    dlz_x = 96,              -- missile range scale (launch zone): scale line x, mrad right of the LOS
    dlz_y = -50,             --   bottom of the scale (zero range), mrad
    dlz_height = 110,        --   scale height, mrad
    cockpit_blank = 1,       -- 1 = blank the whole HMD while looking down into the cockpit
    cockpit_el0 = 15,        -- cockpit zone: below -(el0 + slope x |azimuth|) degrees,
    cockpit_slope = 0.25,    --   within 90 degrees of the nose (instrument panel, consoles)
    bias_x = 0,              -- mrad added to every world-fixed symbol (alignment trim)
    bias_y = 0,
    stroke = 1.5,            -- line width, mrad
    text = 12.5,             -- data block character height, mrad
    label = 10,              -- contact label character height, mrad
    small = 8.5,             -- DIAG page character height, mrad
    color = {70, 255, 110, 255},
}
