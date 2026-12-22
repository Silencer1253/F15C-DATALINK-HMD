#!/bin/bash
# Runs every offline check against the built package (not the source tree).
# usage: python3 build.py && bash tests/run_all.sh
# Needs lua5.1 + luac5.1, python3 (numpy for the pose check) and PowerShell 7 (pwsh, for the
# installer checks). Steps whose inputs are not in the repository are skipped:
#   pose      tools/f15c_cockpit_scene_2.9.31.json (read from the DCS cockpit model, not distributed)
#   ps_*      pwsh not found (set PWSH=/path/to/pwsh)
#   upgrades  older release folders under $F15_OLD_PKGS (default /tmp): f15_090, f15_091, f15_093, f15_096
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(sed -n 's/^VERSION = "\(.*\)"$/\1/p' "$ROOT/build.py")
B=$ROOT/build/F15C_DL_v${VERSION}_Release
W=$ROOT/sim/buildgames/DCS
S=$ROOT/sim
T=$ROOT/tests
export F15_ROOT=$ROOT
test -d "$B" || { echo "no build for $VERSION: run python3 build.py first"; exit 1; }
rm -rf $ROOT/sim/buildgames
mkdir -p $W/Mods/tech $W/Scripts/Hooks $W/Logs $W/Config
cp -r $B/SavedGames/Mods/tech/F15C_DL $W/Mods/tech/F15C_DL   # a copy: relative paths to Config must resolve as on Windows
cp $B/SavedGames/Scripts/Hooks/F15DL_bullseye.lua $W/Scripts/Hooks/
export F15_WRITEDIR=$W/
cd $T
fails=0
step() { local name=$1; shift; if "$@" > /tmp/run_$name.txt 2>&1; then echo "OK   $name $(grep -c '^PASS' /tmp/run_$name.txt) PASS"; else echo "FAIL $name"; grep -E 'FAIL|rror' /tmp/run_$name.txt | head -5; fails=$((fails+1)); fi; }
compile() { local bad=0; while IFS= read -r -d '' f; do luac5.1 -p "$f" || bad=$((bad+1)); done < <(find $B -name '*.lua' -print0); echo "PASS $(find $B -name '*.lua' | wc -l) files compiled"; return $bad; }
step luac compile
step hook lua5.1 sim_hook.lua
for s in tws twsfc3 twszone stt sensor denied mig; do step export_$s lua5.1 sim_export.lua $s; done
step missiles lua5.1 sim_missiles.lua
step device bash -c "lua5.1 sim_export.lua tws >/dev/null && lua5.1 sim_device.lua /tmp/run_dev.json range+ range- thrt thrt center center page page cal item left right up down save reset cal && echo PASS device"
step robust lua5.1 sim_robust.lua
step cursor lua5.1 sim_cursor.lua $S/params_cursor.json
step cal lua5.1 sim_cal.lua
step user lua5.1 sim_user.lua
step bench lua5.1 bench_export.lua 4000 30 60 check
# TSD map: with F15_DCS_DIR pointing at a DCS installation (or a copy of its
# Mods/terrains/<theatre>/RasterCharts/rasterCharts.sup5 files), the page is
# built with that theatre's chart tiles (F15_THEATRE, default Caucasus).
if [ -n "$F15_DCS_DIR" ] && [ -f "$F15_DCS_DIR/Mods/terrains/${F15_THEATRE:-Caucasus}/RasterCharts/rasterCharts.sup5" ]; then
    printf 'F15TER1\n%s\n%s\n' "${F15_THEATRE:-Caucasus}" "$F15_DCS_DIR/" > $W/Logs/F15DL_terrain_v1.txt
else echo "SKIP TSD map tiles (set F15_DCS_DIR to a DCS folder with Mods/terrains/<theatre>/RasterCharts)"; fi
step indicator lua5.1 sim_indicator.lua $S/elements.json
step hmd_settings lua5.1 sim_hmd_settings.lua
step hmd_indicator lua5.1 sim_hmd_indicator.lua $S/hmd_elements.json
step hmd lua5.1 sim_hmd.lua $S
for io in dcs vbuf nobuf lostflush sticky; do step hmd_$io env HMD_IO=$io lua5.1 sim_hmd.lua /tmp; done
step lines python3 -I check_lines.py $S/elements.json
step textures python3 -I check_textures.py $B/SavedGames/Mods/tech/F15C_DL
step iews_tws lua5.1 sim_iews.lua tws $S/params_iews_tws.json
step iews_adi env F15_EXPECT_PAGE=2 lua5.1 sim_iews.lua tws $S/params_iews_adi.json 20:rb7
step iews_denied lua5.1 sim_iews.lua denied $S/params_iews_denied.json
step iews_ecm_fail env F15_ECM=fail lua5.1 sim_iews.lua tws /tmp/params_iews_ecm_fail.json
step iews_ecm_none env F15_ECM=none lua5.1 sim_iews.lua tws /tmp/params_iews_ecm_none.json
step vsd_sensor lua5.1 sim_iews.lua sensor $S/params_vsd_sensor.json
SCENE=$ROOT/tools/f15c_cockpit_scene_2.9.31.json
if [ -f "$SCENE" ]; then
step pose bash -c "python3 -I check_pose.py $S/elements.json $SCENE > /tmp/pose_out.txt; cat /tmp/pose_out.txt; grep -q 'zero offsets == base pose: True' /tmp/pose_out.txt && grep -q '^PASS page matches the PACS glass' /tmp/pose_out.txt && echo PASS pose"
else echo "SKIP pose (needs $SCENE, read from the DCS cockpit model; not distributed)"; fi
step full_tws lua5.1 sim_full.lua tws $S/params_final_tws.json
step full_stt lua5.1 sim_full.lua stt $S/params_final_stt.json 5:center 6:range-
step full_160 lua5.1 sim_full.lua tws $S/params_final_160.json 5:range+
step full_sensor lua5.1 sim_full.lua sensor $S/params_final_sensor.json 5:thrt
step full_diag lua5.1 sim_full.lua tws $S/params_final_diag.json 5:page
step full_cal lua5.1 sim_full.lua tws $S/params_final_cal.json 5:cal 8:right 9:right 10:item 11:up 12:item 13:item 14:left
step quaggles_split lua5.1 sim_quaggles.lua $B split
step quaggles_legacy lua5.1 sim_quaggles.lua $B legacy
export PW=${PWSH:-$(command -v pwsh || echo /opt/pwsh/pwsh)}
OLD=${F15_OLD_PKGS:-/tmp}
if [ -d $OLD/f15_090 ] && [ -d $OLD/f15_091 ] && [ -d $OLD/f15_093 ] && [ -d $OLD/f15_096 ]; then export F15_HAVE_OLD=1; FLOW_N=61; else export F15_HAVE_OLD=0; FLOW_N=23; fi
if [ -x "$PW" ]; then
step ps_tools $PW -NoProfile -File ps/test_tools.ps1 -PkgRoot $B
step ps_flow bash -c "bash ps/flow.sh > /tmp/flow_out.txt 2>&1; cat /tmp/flow_out.txt; { [ $F15_HAVE_OLD = 0 ] || grep -q 'old table restored after rollback' /tmp/flow_out.txt; } && ! grep -q FAIL /tmp/flow_out.txt && test \$(grep -c '^PASS' /tmp/flow_out.txt) -eq $FLOW_N"
[ $F15_HAVE_OLD = 1 ] || echo "SKIP upgrade steps 7-12 of ps_flow (older release folders not found under $OLD)"
else echo "SKIP ps_tools, ps_flow (PowerShell 7 not found; set PWSH=/path/to/pwsh)"; fi
grep 'elements ' /tmp/run_indicator.txt /tmp/run_hmd_indicator.txt
grep '^COST' /tmp/run_hmd.txt
echo "failures: $fails"
exit $fails
