-- HMD settings, shared by the HMD device and the helmet page. Angles are in
-- degrees, display positions in milliradians (mrad) from the line of sight
-- (x right, y up). Any numeric field can be overridden without editing this
-- file: create Saved Games/DCS/Mods/tech/F15C_DL/hmd_user.lua returning a
-- table, e.g.  return {bias_y=-3, contact_fov=12, scale=1.5, brightness=300}
-- (read as data: code in that file is not run).
return {
    version = "2.0.0",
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
    scale = 1.5,             -- 2.0: 1.5 (1.1.0-1.x: 1.3)
    stroke = 2.4,            -- line width, mrad (2.0: 2.4; 1.x: 1.8)
    text = 12.5,             -- data block character height, mrad
    label = 11.5,            -- contact label and data block character height, mrad (2.0: 11.5; 1.x: 10)
    small = 9.5,             -- small characters (range bar, DIAG page), mrad (2.0: 9.5; 1.x: 8.5)
    -- Colour (2.0): as the FC3 HUD draws its symbols: pure green light added to
    -- the view. On the user's screenshots the HUD adds about 0, 105-115, 0 over
    -- the darkened HUD glass (its red and blue stay those of the background),
    -- so the HMD adds green at luminosity 115. Visibility against white cloud
    -- is the HUD's too (user's choice). Drawn non-additively (blend = 0) DCS
    -- shows an indicator colour at half its value, opaque, in this pass:
    -- 55, 228, 145 came out 27, 114, 72 and 60, 255, 60 at 180 a dark green.
    color_r = 0,
    color_g = 255,
    color_b = 0,
    blend = 1,               -- 1 = light added to the view, as the HUD; 0 = colour drawn over the view
    brightness = 115,        -- blend 1: luminosity of lines and symbols (255 = the colour at full)
    text_brightness = 115,   -- blend 1: luminosity of characters
    opacity = 255,           -- blend 0 only: opacity
    outline = 0,             -- edge round lines and characters, mrad; 0 = none (blend 0 only)
    outline_alpha = 170,     -- its opacity, 0-255
    edge_r = 0,              -- its colour
    edge_g = 25,
    edge_b = 10,
    bold = 0.07,             -- characters drawn twice, this fraction of their height apart; 0 = once
    -- Render pass (2.0): 1 = after the post effects, as ED's A-10C II Scorpion
    -- HMCS, and after the plugin's other displays, so the VSD frame and the
    -- PACS page (also drawn after the post effects) cannot cover the HMD;
    -- 0 = the 1.x pass (general, with HDR glow; those displays draw over it).
    after_posteffects = 1,
}
