-- ENG page (2.0), laid out after the F-15E MPD ENGINE format: RPM, turbine
-- temperature, fuel flow, nozzle position and oil pressure for each engine,
-- then the cruise data block (range and time on the fuel above END FUEL at
-- the present flow and ground speed). Positions in display units, measured
-- on the F-15E screenshot. Values: Systems/iews_device.lua (F15IW_*).
-- COMMAND ALT / COMMAND MACH, ATDP TEST, 800 ENM B, RCD and M are drawn as
-- on the F-15E page; the F-15C has no data behind them.
return function(L,cfg)
local A="F15IW_ENG"
local WHITE={225,230,225,255}
local CHAR_W=L.CHAR_W
L.CHAR_W=0.25                     -- the F-15E display font is narrow
local n=0
local function name(s) n=n+1;return "F15IW_E_"..s.."_"..n end
local BIG,SMALL=0.088,0.062
local function text(x,y,label,size,align,gates)
    local p,c=L.gate(gates)
    L.text(name("T"),A,x,y,size or BIG,WHITE,align or "LeftCenter",label,nil,p,c,L.PASSES_LIGHT)
end
local function value(x,y,param,format,gates,align,size)
    L.value_text(name("V"),A,x,y,size or BIG,WHITE,align or "LeftCenter",format,param,gates or {},L.PASSES_LIGHT)
end
local XL,XC1,XC2=-0.630,0.0125,0.505

text(XL,0.520,"ENGINE")
text(XC1,0.520,"L")
text(XC2,0.520,"R")
local rows={
    {"RPM%","RPM_L","RPM_R","ENG_OK"},
    {"TEMP  C","EGT_L","EGT_R","ENG_OK"},
    {"FF/PPH","FF_L","FF_R","ENG_OK"},
    {"NOZ POS%","NOZ_L","NOZ_R","NOZ_OK"},
    {"OIL PSI","OIL_L","OIL_R","OIL_OK"},
}
for i,r in ipairs(rows) do
    local y=0.440-(i-1)*0.0668
    text(XL,y,r[1])
    local ok={{"F15IW_"..r[4],.5,1.5}}
    value(XC1,y,"F15IW_"..r[2],"%.0f",ok)
    value(XC2,y,"F15IW_"..r[3],"%.0f",ok)
    local none={{"F15IW_"..r[4],-.5,.5}}
    text(XC1,y,"--",BIG,nil,none)
    text(XC2,y,"--",BIG,nil,none)
end

text(0.020,-0.020,"CRUISE DATA",BIG,"CenterCenter")
local cy={-0.105,-0.167,-0.228,-0.289}
text(XL,cy[1],"RANGE NM")
value(XC1,cy[1],"F15IW_RANGE","%.0f",{{"F15IW_ENG_OK",.5,1.5}})
text(XL,cy[2],"TIME HRS MIN")
-- hh:mm split at the colon from two numbers (no string parameters)
local XCOLON=XC1+0.076
value(XCOLON,cy[2],"F15IW_TIME_H","%02.0f",{{"F15IW_ENG_OK",.5,1.5}},"RightCenter")
value(XCOLON,cy[2],"F15IW_TIME_M",":%02.0f",{{"F15IW_ENG_OK",.5,1.5}},"LeftCenter")
text(XL,cy[3],"COMMAND ALT KFT")
text(XC1,cy[3],"0")
text(XL,cy[4],"COMMAND MACH")
text(XC1,cy[4],"0.00")

text(0.020,-0.680,"END",SMALL,"CenterCenter")
text(0.020,-0.735,"FUEL",SMALL,"CenterCenter")
value(0.020,-0.790,"F15IW_END_FUEL","%.0f",nil,"CenterCenter",SMALL)
text(0.590,-0.735,"800 ENM",SMALL,"CenterCenter")
text(0.590,-0.790,"B",SMALL,"CenterCenter")

text(-0.573,0.810,"ATDP",L.LEGEND,"CenterCenter")
text(-0.573,0.750,"TEST",L.LEGEND,"CenterCenter")
L.vtext(name("RCD"),A,0.93,-0.287,"RCD",L.LEGEND,WHITE)
text(0.93,-0.573,"M",L.LEGEND,"CenterCenter")
L.CHAR_W=CHAR_W
end
