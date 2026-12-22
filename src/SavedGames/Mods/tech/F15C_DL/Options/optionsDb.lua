-- Options menu -> MODS -> F-15C DL. Stored by DCS in Saved Games/DCS/Config/options.lua
-- (options.plugins.F15C_DL); read by Cockpit/Scripts/options.lua when the cockpit loads.
local DbOption = require('Options.DbOption')
return {
    f15dl_iews = DbOption.new():setValue(1):combo({
        DbOption.Item(_('IEWS display: RWR / ADI / ENG')):Value(1),
        DbOption.Item(_('Stock TEWS')):Value(0),
    }),
    f15dl_map = DbOption.new():setValue(1):combo({
        DbOption.Item(_('On')):Value(1),
        DbOption.Item(_('Off (saves video memory)')):Value(0),
    }),
    f15dl_vsd = DbOption.new():setValue(1):combo({
        DbOption.Item(_('FC3 radar + datalink layer')):Value(1),
        DbOption.Item(_('Plugin VSD (own radar picture)')):Value(2),
        DbOption.Item(_('Stock VSD')):Value(0),
    }),
    f15dl_hudf = DbOption.new():setValue(1):combo({
        DbOption.Item(_('On (darker glass, clearer symbols)')):Value(1),
        DbOption.Item(_('Off')):Value(0),
    }),
}
