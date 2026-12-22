-- Diagnostics page (PAGE 0): export health and file ages.
return function(L,cfg)
local D="F15DL_DIAG"
L.text("F15DL_DIAG_TITLE",D,0,0.86,0.058,L.GREEN,"CenterCenter","F-15C DL DIAG  V"..cfg.version)
local rows={
    {"EXPORT","EXPORT %.0f","F15DL_D_EXPORT"},
    {"SRC","SRC %.0f","F15DL_SRC"},
    {"TRACKS","TRACKS %.0f","F15DL_COUNT"},
    {"THREATS","THREATS %.0f","F15DL_THR_COUNT"},
    {"ROUTE","ROUTE %.0f","F15DL_ROUTE_N"},
    {"SEARCH","SEARCH %.0f","F15DL_D_SCAN"},
    {"LOCKS","LOCKS %.0f","F15DL_D_LOCKS"},
    {"RADAR","RADAR %.0f","F15DL_D_RADAR"},
    {"RMODE","RMODE %.0f","F15DL_RMODE"},
    {"HDG","HDG %.0f","F15DL_HDG"},
}
for i,row in ipairs(rows) do
    L.value_text("F15DL_DIAG_"..row[1],D,-0.82,0.70-(i-1)*0.115,0.052,L.GREEN,"LeftCenter",row[2],row[3],{})
end
local ages={{"AGE_T","TRK %.1f","F15DL_AGE_T"},{"AGE_S","STS %.1f","F15DL_AGE_S"},{"AGE_R","RDR %.1f","F15DL_AGE_R"},{"AGE_H","THR %.1f","F15DL_AGE_H"},
    {"AGE_A","ARM %.1f","F15DL_AGE_A"},{"AGE_P","POS %.1f","F15DL_AGE_P"}}
L.text("F15DL_DIAG_AGES",D,0.20,0.70,0.052,L.WHITE,"LeftCenter","FILE AGE S")
for i,row in ipairs(ages) do
    L.value_text("F15DL_DIAG_"..row[1],D,0.20,0.585-(i-1)*0.115,0.052,L.WHITE,"LeftCenter",row[2],row[3],{})
end
L.value_text("F15DL_DIAG_CAL",D,0.20,-0.105,0.052,L.CYAN,"LeftCenter","CAL X %.1f","F15DL_CAL_DX_MM",{})
L.text("F15DL_DIAG_HINT",D,0,-0.84,0.042,L.GRAY,"CenterCenter","SRC 1 L16  0 RDR ONLY  -1 NO DATA")
-- 2.0: PB 3 returns to SIT (the format row comes from pacs_menu.lua)
L.legend("F15DL_DIAG_LEG",D,cfg.pb[3][1],cfg.pb[3][2],"DIAG",nil,{})
end
