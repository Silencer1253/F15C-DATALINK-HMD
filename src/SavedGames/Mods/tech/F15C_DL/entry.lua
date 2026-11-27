declare_plugin("F15C_DL", {
    installed = true, dirName = current_mod_path,
    displayName = _("F-15C DL MPCD SIT"), version = "1.0.0",
    state = "installed", developerName = "Silencer1253",
    info = _("F-15C datalink situation display on the lower-left MPCD (PACS) screen and a helmet display (HMD)"),
    load_immediately = true,
})
add_plugin_systems("F15C_DL", "*", current_mod_path .. "/Cockpit/Scripts/", {
    ["F-15C"] = {},
})
plugin_done()
