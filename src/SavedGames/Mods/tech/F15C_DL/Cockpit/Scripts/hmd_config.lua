-- HMD settings, shared by the HMD device and the helmet page. Angles are in
-- degrees, display positions in milliradians (mrad) from the line of sight
-- (x right, y up). Any numeric field can be overridden without editing this
-- file: create Saved Games/DCS/Mods/tech/F15C_DL/hmd_user.lua returning a
-- table, e.g.  return {bias_y=-3, contact_fov=12, scale=1.5, brightness=300}
-- (read as data: code in that file is not run).
return {
    version = "1.1.0",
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
    dlz_scale_mode = 1,      --   top of the scale: 1 = the radar's range setting, as on the HUD
                             --   (10 NM with an AIM-9); 0 = automatic, 1.15 x RAERO
    cockpit_blank = 1,       -- 1 = blank the whole HMD while looking down into the cockpit
    cockpit_el0 = 15,        -- cockpit zone: below -(el0 + slope x |azimuth|) degrees,
    cockpit_slope = 0.25,    --   within 90 degrees of the nose (instrument panel, consoles)
    bias_x = 0,              -- mrad added to every world-fixed symbol (alignment trim)
    bias_y = 0,
    -- Size: every symbol, character and data block position is multiplied by
    -- scale (1 = the 1.0.0 layout). Where world-fixed symbols point is not.
    -- The sizes below and dlz_x/dlz_y/dlz_height are before scale.
    scale = 1.3,
    stroke = 1.8,            -- line width, mrad
    text = 12.5,             -- data block character height, mrad
    label = 10,              -- contact label character height, mrad
    small = 8.5,             -- DIAG page character height, mrad
    -- Colour: the green of ED's F-16C HUD, materials["HUD"] = {2, 255, 20, 385}
    -- in its Cockpit/Scripts/materials.lua (1.0.0 used a paler 70, 255, 110).
    -- The fourth value is the luminosity of the additive symbology: lines at
    -- that HUD's 385, brighter than 255 in daylight; characters at 255.
    color_r = 2,
    color_g = 255,
    color_b = 20,
    brightness = 385,        -- lines and symbols
    text_brightness = 255,   -- characters
}
