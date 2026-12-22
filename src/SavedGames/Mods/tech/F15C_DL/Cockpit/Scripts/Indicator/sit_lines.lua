-- Variable-length lines, already clipped to the glass by the device:
--   L1/L2 scan-limit lines (white, to the range circle), L3 ownship lock line
--   (solid cyan), L4-L8 route legs (white). Root moved to X/Y, turned by ANG.
-- L1/L2 hang under F15DL_SITONLY (2.0: not on the TSD).
-- Any length L is drawn with two segments of one length band [S, 2S]: one
-- from the root (0..S) and one ending at L (L-S..L), moved out by LEN. Their
-- union is exactly 0..L, so a line costs two draw calls at any length. The
-- segments are opaque, so the overlap in the middle does not show.
return function(L,cfg)
local S="F15DL_SIT"
local function bline(n,color,lmax,width,parent)
    local prefix="F15DL_L"..n.."_"
    local len=prefix.."LEN"
    local root=L.mover(prefix.."ROOT",parent or S,prefix.."X",prefix.."Y",{{prefix.."ON",.5,1.5}})
    local turn=L.node(prefix.."TURN",root,nil,{prefix.."ANG"},{{"rotate_using_parameter",0,1}})
    local band,s=1,lmax/2
    while s>=0.006 do
        local hi=(band==1) and lmax+1 or 2*s
        local p,c=L.gate({{len,s,hi}})
        local v,ix=L.stroke({{0,0,0,s}},width)
        L.mesh(prefix.."B"..band.."_A",turn,v,ix,color,p,c,true)
        local params,controllers=L.gate({{len,s,hi}})
        controllers[#controllers+1]={"move_up_down_using_parameter",L.param(params,len),L.half}
        local tip=L.node(prefix.."B"..band.."_TIP",turn,nil,params,controllers)
        local v2,ix2=L.stroke({{0,-s,0,0}},width)
        L.mesh(prefix.."B"..band.."_B",tip,v2,ix2,color,nil,nil,true)
        band,s=band+1,s/2
    end
end
bline(1,L.WHITE,2.0,0.00030,"F15DL_SITONLY") -- radar scan limits: SIT only
bline(2,L.WHITE,2.0,0.00030,"F15DL_SITONLY")
for n=4,3+cfg.route_points-1 do bline(n,L.WHITE,2.8,0.00030) end
bline(3,L.CYAN,2.0,0.00050)
end
