-- F-15C DL: SIT / TSD / ARMT on the lower-left MPCD (PACS), RWR / ADI on the
-- right display (F-15J IEWS panel by Misuta-T, used with permission) and a
-- helmet display. Cockpit plugin only: no game files are changed.
declare_plugin("F15C_DL", {
    installed = true, dirName = current_mod_path,
    displayName = _("F-15C DL"), shortName = "F15C_DL", fileMenuName = "F15C_DL",
    version = "2.0.0", state = "installed", developerName = "Silencer1253",
    info = _("F-15C datalink displays: SIT / TSD / ARMT on the PACS, RWR / ADI on the IEWS display, and a helmet display (HMD)"),
    load_immediately = true,
    Options = {{name = _("F-15C DL"), nameId = "F15C_DL", dir = "Options"}},
})
mount_vfs_model_path(current_mod_path .. "/Shapes")
mount_vfs_texture_path(current_mod_path .. "/Textures")
add_plugin_systems("F15C_DL", "*", current_mod_path .. "/Cockpit/Scripts/", {
    ["F-15C"] = {},
})
plugin_done()
