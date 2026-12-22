-- Test stub of DCS Scripts/Aircrafts/_Common/Cockpit/elements_defs.lua
METERS=1
MILLYRADIANS=2
h_clip_relations={NULL=0,COMPARE=1,REWRITE_LEVEL=2,INCREASE_LEVEL=3,DECREASE_LEVEL=4,INCREASE_IF_LEVEL=5,DECREASE_IF_LEVEL=6}
blend_mode={IBM_REGULAR=0,IBM_NO_WRITECOLOR=1,IBM_REGULAR_ADDITIVE_ALPHA=2}
ELEMENTS=ELEMENTS or {}
function SetScale(s) SCALE=s end
-- Internal units per scale unit: metres for METERS, 1/1000 for MILLYRADIANS.
function GetScale() return SCALE==MILLYRADIANS and 0.001 or 1 end
function MakeMaterial(tex,color) return {kind='material',texture=tex,color=color} end
function MakeFont(spec,color) return {kind='font',spec=spec,color=color} end
local kinds={ceSimple=true,ceMeshPoly=true,ceStringPoly=true,ceTexPoly=true}
function CreateElement(kind) assert(kinds[kind],'unexpected element type '..tostring(kind)) return {kind=kind} end
function Add(e) ELEMENTS[#ELEMENTS+1]=e end
