-- Calibration page (PAGE 2): see-through background, the cyan frame on the
-- screen edges as built, yellow corner marks that follow the SIZE item live
-- (the size itself is applied at the next cockpit load), centre cross and the
-- live values. Saved on CAL save and on leaving CAL.
return function(L,cfg,geo)
local C="F15DL_CAL"
local ex,ey=geo.width/2/L.half,geo.height/2/L.half
L.line("F15DL_CAL_FRAME",C,L.box(0,0,ex,ey),L.CYAN,nil,nil,{width=0.0006,boost=true})
L.line("F15DL_CAL_CROSS",C,{{-0.12,0,0.12,0},{0,-0.12,0,0.12}},L.CYAN)
L.line("F15DL_CAL_GRID",C,{{-ex,ey/2,ex,ey/2},{-ex,-ey/2,ex,-ey/2},{-ex/2,-ey,-ex/2,ey},{ex/2,-ey,ex/2,ey}},
    L.alpha(L.CYAN,90),nil,nil,{nohalo=true})
-- Corner marks at +/- half width / half height of the pending size (DU).
-- Each corner moves with positive gains only: CX/CY and their negatives.
local k=0.12
local corners={{"F15DL_CAL_CXN","F15DL_CAL_CY",-1,1},{"F15DL_CAL_CX","F15DL_CAL_CY",1,1},
    {"F15DL_CAL_CX","F15DL_CAL_CYN",1,-1},{"F15DL_CAL_CXN","F15DL_CAL_CYN",-1,-1}}
for i,c in ipairs(corners) do
    local node=L.mover("F15DL_CAL_CORNER_"..i,C,c[1],c[2])
    local sx,sy=c[3],c[4]
    L.line("F15DL_CAL_CORNER_MARK_"..i,node,{{0,0,0,-sy*k},{0,0,-sx*k,0}},L.YELLOW,nil,nil,{width=0.0005})
end
L.text("F15DL_CAL_TITLE",C,0,0.80,0.060,L.YELLOW,"CenterCenter","MPCD ALIGN")
local items={"MOVE","SIZE","DEPTH","ROT","TILT"}
for i,label in ipairs(items) do
    local x=-0.72+(i-1)*0.36
    L.text("F15DL_CAL_ITEM_"..i,C,x,0.62,0.048,L.WHITE,"CenterCenter",label)
    local p,c=L.gate({{"F15DL_CAL_ITEM",i-.1,i+.1}})
    L.line("F15DL_CAL_ITEM_BOX_"..i,C,L.box(x,0.62,0.155,0.042),L.YELLOW,p,c,{width=0.0005})
end
local rows={
    {"DX","X %.1f MM","F15DL_CAL_DX_MM",-0.56,0.42},{"DY","Y %.1f MM","F15DL_CAL_DY_MM",0.06,0.42},
    {"W","W %.1f MM","F15DL_CAL_W_MM",-0.56,0.30},{"H","H %.1f MM","F15DL_CAL_H_MM",0.06,0.30},
    {"DZ","Z %.1f MM","F15DL_CAL_DZ_MM",-0.56,0.18},{"ROLL","R %.2f DEG","F15DL_CAL_ROLL_DEG",0.06,0.18},
    {"PITCH","P %.2f DEG","F15DL_CAL_PITCH_DEG",-0.56,-0.20},{"YAW","YAW %.2f DEG","F15DL_CAL_YAW_DEG",0.06,-0.20},
}
for _,row in ipairs(rows) do
    L.value_text("F15DL_CAL_V_"..row[1],C,row[4],row[5],0.044,L.WHITE,"LeftCenter",row[2],row[3],{})
end
L.text("F15DL_CAL_RESTART",C,0,-0.32,0.040,L.AMBER,"CenterCenter","SIZE: RESTART MISSION TO APPLY",nil,
    L.gate({{"F15DL_CAL_RESTART",.5,1.5}}))
L.text("F15DL_CAL_SAVED",C,0,-0.44,0.050,L.GREEN,"CenterCenter","SAVED",nil,L.gate({{"F15DL_CAL_SAVED",.5,1.5}}))
L.text("F15DL_CAL_UNSAVED",C,0,-0.44,0.050,L.AMBER,"CenterCenter","NOT SAVED",nil,L.gate({{"F15DL_CAL_SAVED",-.1,.1}}))
L.text("F15DL_CAL_HINT1",C,0,-0.58,0.038,L.CYAN,"CenterCenter","ITEM: MOVE SIZE DEPTH ROT TILT")
L.text("F15DL_CAL_HINT2",C,0,-0.68,0.038,L.CYAN,"CenterCenter","TAP = 1 STEP   HOLD = REPEAT")
L.text("F15DL_CAL_HINT3",C,0,-0.78,0.034,L.GRAY,"CenterCenter","BASE POSE: F-15C COCKPIT MODEL")
end
