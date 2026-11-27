-- Shared by the cockpit device and the MPCD indicator. Display units (DU):
-- the screen centre is 0,0 and half of the smaller screen side is 1.0.
-- Layout follows the F-15E SIT: compass circle centred on the display,
-- DECENTERED puts ownship low; range = ownship to the top of the circle.
return {
    version = "0.9.12",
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
}
