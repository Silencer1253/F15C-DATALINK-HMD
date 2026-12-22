-- Shared by the cockpit device and the MPCD indicator. Display units (DU):
-- the screen centre is 0,0 and half of the smaller screen side is 1.0.
-- Layout follows the F-15E SIT: compass circle centred on the display,
-- DECENTERED puts ownship low; range = ownship to the top of the circle.
return {
    version = "2.0.0",
    capacity = 96,                         -- drawn track slots; nearest tracks win
    ranges = {5, 10, 20, 40, 80, 160, 320}, -- NM
    default_range = 5,                     -- 80 NM
    compass = 0.80,                        -- compass circle radius
    decenter = 0.34,                       -- ownship offset below centre in DECENTERED
    plot = {-0.86, 0.86, -0.86, 0.86},     -- xmin, xmax, ymin, ymax for symbols
    glass = 0.965,                         -- half size of the clip box for lines / rings
    threat_slots = 12,
    threat_dashes = 64,
    route_points = 6,                      -- current steerpoint + next five
    type_length = 10,                      -- characters of the locked target type
    type_size = 0.050,                     -- type-name character height
    type_pitch = 0.034,                    -- type-name character pitch
    vsd_slots = 24,                        -- VSD contact slots (nearest first)
    -- 2.0: PACS text scale. 1.6 makes its digits about as large to the eye
    -- as the HUD's (HUD digits ~3.3 mrad in the user's screenshots; PACS
    -- digits 2.1 mm at 0.92 m before). Side-rail legends stop at 1.3 so the
    -- letter stacks of neighbouring buttons stay apart. geometry_user.lua
    -- pacs_text = <0.8 .. 2.0> overrides it.
    pacs_text = 1.6,
    pacs_text_side = 1.3,
    -- 2.0: legend positions of the PACS buttons PB 1-20 (F-15E numbering).
    -- From the FC3 cockpit model's MFD_0..19 boxes projected on the screen
    -- plane (tools/fc3_pacs_buttons.json): left rail x -1.31, right rail
    -- x +1.11, bottom row y -1.12, top row y +1.20; the legends sit just
    -- inside the glass edge, level with their buttons.
    pb = {
        {-0.935, 0.684}, {-0.935, 0.359}, {-0.935, 0.037}, {-0.935,-0.279}, {-0.935,-0.598},
        {-0.732,-0.965}, {-0.410,-0.965}, {-0.094,-0.965}, { 0.230,-0.965}, { 0.550,-0.965},
        { 0.935,-0.598}, { 0.935,-0.279}, { 0.935, 0.037}, { 0.935, 0.359}, { 0.935, 0.684},
        { 0.550, 0.965}, { 0.230, 0.965}, {-0.094, 0.965}, {-0.410, 0.965}, {-0.732, 0.965},
    },
}
