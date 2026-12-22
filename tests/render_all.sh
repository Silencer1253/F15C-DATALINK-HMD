#!/bin/bash
# Renders every page of the built package to PNGs (after run_all.sh, which
# builds sim/elements.json and sim/iews_elements.json).
# usage: bash tests/render_all.sh <out dir>
#   F15_TILES=<chart tile zip(s)>  for the TSD map (optional)
#   F15_TSD_OWN="x,z"             ownship position for the TSD render (over the tiles at hand)
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-/tmp/f15dl_renders}
mkdir -p "$OUT"
export F15_ROOT=$ROOT F15_WRITEDIR=$ROOT/sim/buildgames/DCS/
S=$ROOT/sim
cd "$ROOT/tests"
run() { local name=$1; shift; lua5.1 sim_iews.lua "$@" > "$OUT/$name.txt" 2>&1 || { echo "FAIL $name"; grep FAIL "$OUT/$name.txt"; }; }
run sit tws $S/p_sit.json
run sit_c tws $S/p_sit_c.json 20:pb2
F15_OWN_XZ=${F15_TSD_OWN:-200000,400000} run tsd tws $S/p_tsd.json 20:tsd 25:pb14
F15_OWN_XZ=${F15_TSD_OWN:-200000,400000} run tsd_bright tws $S/p_tsd_bright.json 20:tsd 25:pb14 30:pb4 35:pb4 40:pb4
F15_PAYLOAD=fc3 run armt tws $S/p_armt.json 20:armt
run diag tws $S/p_diag.json 20:pb3
run adi tws $S/p_adi.json 20:rb7
run eng tws $S/p_eng.json 20:rb9
run rwr_denied denied $S/p_rwr_denied.json
run vsd_sensor sensor $S/p_vsd_sensor.json
R() { python3 -I render.py "$@" | sed 's/^/  /'; }
R $S/elements.json $S/p_sit.json "$OUT/1_SIT.png" "PACS  SIT DECENTERED (80 NM)"
R $S/elements.json $S/p_sit_c.json "$OUT/1_SIT_CENTERED.png" "PACS  SIT CENTERED (80 NM)"
R $S/elements.json $S/p_tsd.json "$OUT/2_TSD.png" "PACS  TSD (40 NM, map BRT 2)"
R $S/elements.json $S/p_tsd_bright.json "$OUT/2_TSD_BRT5.png" "PACS  TSD (40 NM, map BRT 5)"
R $S/elements.json $S/p_armt.json "$OUT/3_ARMT.png" "PACS  ARMT"
R $S/elements.json $S/p_diag.json "$OUT/4_DIAG.png" "PACS  DIAG"
F15_SET=F15IW_BLINK=1 R $S/iews_elements.json $S/p_sit.json "$OUT/5_IEWS_RWR.png" "IEWS  RWR (flashing symbols shown)"
R $S/iews_elements.json $S/p_adi.json "$OUT/6_IEWS_ADI.png" "IEWS  ADI"
R $S/iews_elements.json $S/p_eng.json "$OUT/6_IEWS_ENG.png" "IEWS  ENG"
R $S/iews_elements.json $S/p_rwr_denied.json "$OUT/7_IEWS_RWR_NODATA.png" "IEWS  RWR (no RWR export)"
# VSD option 1: the datalink layer alone (FC3 draws the radar picture under it; F15_VSD_BG=image.png:x0,y0,x1,y1
# puts a capture of FC3's radar picture under it, the box being FC3's viewport in that image)
F15_BG=${F15_VSD_BG:-} R $S/vsd_dl_elements.json $S/p_sit.json "$OUT/8_VSD_LAYER.png" "VSD option 1  datalink layer (FC3 draws the rest)"
R $S/vsd_elements.json $S/p_sit.json "$OUT/8_VSD_DATALINK.png" "VSD option 2  TWS with the datalink picture"
R $S/vsd_elements.json $S/p_vsd_sensor.json "$OUT/9_VSD_RADAR_ONLY.png" "VSD option 2  radar only (no datalink)"
