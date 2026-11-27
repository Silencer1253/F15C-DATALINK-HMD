declare_plugin("F15C_DL", {
    installed = true, dirName = current_mod_path,
    displayName = _("F-15C DL MPCD SIT"), version = "0.9.12",
    state = "installed", developerName = "Local prototype",
    info = _("F-15C datalink situation display on the lower-left MPCD (PACS) screen and a helmet display (HMD)"),
    load_immediately = true,
})
add_plugin_systems("F15C_DL", "*", current_mod_path .. "/Cockpit/Scripts/", {
    ["F-15C"] = {},
})
plugin_done()
