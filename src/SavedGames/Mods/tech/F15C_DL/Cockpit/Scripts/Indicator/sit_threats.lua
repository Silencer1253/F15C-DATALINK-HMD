-- SAM / EWR threat rings (F-15E SIT colours): amber outside the ring with the
-- radar on, magenta with ownship inside, gray with the radar off. Each ring
-- is a fixed set of tangent dashes pushed out to the projected radius, so it
-- scales with the range; the device hides dashes beyond the glass edge.
-- The site type label (10 = SA-10, S = EWR, ...) sits at the ring centre.
return function(L,cfg,labels)
local S="F15DL_SIT"
local N,D=cfg.threat_slots,cfg.threat_dashes
local colors={[0]=L.AMBER,[1]=L.MAGENTA,[2]=L.GRAY}
local half_dash=0.026
local codes={}
for code,_ in pairs(labels) do codes[#codes+1]=code end
table.sort(codes)
L.node("F15DL_THREATS",S,{0,0},{"F15DL_THRT"},{{"parameter_in_range",0,.5,1.5}})
local dv,di=L.stroke({{-half_dash,0,half_dash,0}},0.00040)
for i=1,N do
    local prefix="F15DL_TH"..i.."_"
    local slot=L.mover(prefix.."POS","F15DL_THREATS",prefix.."X",prefix.."Y",{{prefix.."ON",.5,1.5}})
    for k=1,D do
        local turn=L.turn(prefix.."A"..k,slot,-2*math.pi*(k-1)/D)
        local params,controllers=L.gate({{prefix.."D"..k,.5,1.5}})
        controllers[#controllers+1]={"move_up_down_using_parameter",L.param(params,prefix.."R"),L.half}
        local dash=L.node(prefix.."M"..k,turn,nil,params,controllers)
        for c=0,2 do
            local p,g=L.gate({{prefix.."C",c-.1,c+.1}})
            L.mesh(prefix.."RING"..k.."_"..c,dash,dv,di,colors[c],p,g)
        end
    end
    local label=L.node(prefix.."LABEL",slot,nil,{prefix.."LBL"},{{"parameter_in_range",0,.5,1.5}})
    for c=0,2 do
        L.value_text(prefix.."NUM"..c,label,0,0,0.046,colors[c],"CenterCenter","%.0f",prefix.."CODE",
            {{prefix.."CODE",.5,99.5},{prefix.."C",c-.1,c+.1}},L.PASSES_LIGHT)
        for _,code in ipairs(codes) do
            local p,g=L.gate({{prefix.."CODE",code-.1,code+.1},{prefix.."C",c-.1,c+.1}})
            L.text(prefix.."TXT"..code.."_"..c,label,0,0,0.046,colors[c],"CenterCenter",labels[code],nil,p,g,L.PASS_ONE)
        end
    end
end
end
