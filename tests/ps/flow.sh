#!/bin/bash
# Install/uninstall flow in a sandbox. Linux-only patch: path-containment check
# uses the native separator; manifest hash of the patched file is refreshed.
# Older packages for the upgrade steps (7-12), under $F15_OLD_PKGS (default /tmp):
# f15_090 (0.9.0), f15_091 (0.9.1), f15_093 (0.9.3), f15_096 (0.9.6), each holding the extracted release folder.
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
VERSION=$(sed -n 's/^VERSION = "\(.*\)"$/\1/p' "$ROOT/build.py")
PW=${PW:-$(command -v pwsh || echo /opt/pwsh/pwsh)}
OLD=${F15_OLD_PKGS:-/tmp}
if [ -z "$F15_HAVE_OLD" ]; then
    if [ -d $OLD/f15_090 ] && [ -d $OLD/f15_091 ] && [ -d $OLD/f15_093 ] && [ -d $OLD/f15_096 ]; then F15_HAVE_OLD=1; else F15_HAVE_OLD=0; fi
fi
T=/tmp/f15flow; rm -rf $T; mkdir -p $T
patch_pkg() {  # $1 = package root copied into the sandbox
python3 - "$1" <<'PY'
import hashlib, json, sys
root=sys.argv[1]
p=root+'/PackageTools.ps1'
s=open(p,encoding='utf-8-sig').read()
s=s.replace("$full.StartsWith(([IO.Path]::GetFullPath($Root).TrimEnd('\\') + '\\'), [StringComparison]::OrdinalIgnoreCase)",
            "$full.StartsWith(([IO.Path]::GetFullPath($Root).TrimEnd('\\','/') + [IO.Path]::DirectorySeparatorChar), [StringComparison]::OrdinalIgnoreCase)")
open(p,'w',encoding='utf-8-sig').write(s)
m=json.load(open(root+'/package-manifest.json',encoding='utf-8'))
for e in m['files']:
    if e['path']=='PackageTools.ps1':
        d=open(p,'rb').read(); e['sha256']=hashlib.sha256(d).hexdigest(); e['bytes']=len(d)
json.dump(m,open(root+'/package-manifest.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
PY
}
cp -r $ROOT/build/F15C_DL_v${VERSION}_Release $T/pkg; patch_pkg $T/pkg
G=$T/game; P=$T/profile/DCS
KB="$P/InputCommands/F-15C/Input/keyboard/default.lua"
JS="$P/InputCommands/F-15C/Input/joystick/default.lua"
mkdir -p $G $P/Config
mkdir -p $G/Scripts/Input $G/bin $P/Scripts; touch $G/Scripts/Input/Data.lua $G/bin/DCS.exe
printf -- '-- SRS\r\nlocal srs=1\r\n' > "$P/Scripts/Export.lua"
mkdir -p "$P/Scripts/Hooks"; echo '-- other user hook' > "$P/Scripts/Hooks/DCS-SRS-hook.lua"
cp "$P/Scripts/Export.lua" $T/export_before
echo "== 1 fresh install"
$PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | tail -4
test -f "$P/Mods/tech/F15C_DL/entry.lua" && echo "PASS mod files copied"
test -f "$KB" && test -f "$JS" && test -f "$P/InputCommands/Flaming Cliffs/Input/f-15c/keyboard/default.lua" && echo "PASS input tables copied (F-15C/Input/<device> + legacy Flaming Cliffs)"
test ! -e "$P/InputCommands/F-15C/Input/f-15c" && echo "PASS no 0.9.1-style extra f-15c level"
test -f "$G/Scripts/Hooks/QuagglesInputCommandInjector.lua" && echo "PASS injector installed"
test -f "$P/Scripts/Hooks/F15DL_bullseye.lua" && echo "PASS bullseye hook installed in Saved Games Hooks"
test ! -e "$G/Scripts/Hooks/F15DL_bullseye.lua" && echo "PASS nothing new in game Hooks besides Quaggles"
test ! -e "$P/Config/autoexec.cfg" && echo "PASS no autoexec.cfg"
grep -q "BEGIN F15DL DATALINK" "$P/Scripts/Export.lua" && grep -q "local srs=1" "$P/Scripts/Export.lua" && echo "PASS export block appended, SRS kept"
echo "== 2 reinstall same version"
$PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | tail -1
test "$(grep -c 'BEGIN F15DL DATALINK' "$P/Scripts/Export.lua")" = 1 && echo "PASS no duplicate export block"
echo "== 3 later Export addition then uninstall"
printf -- '-- Tacview later\r\n' >> "$P/Scripts/Export.lua"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -3
test ! -e "$P/Mods/tech/F15C_DL" && echo "PASS plugin folder removed"
test ! -e "$KB" && test ! -e "$JS" && echo "PASS input tables removed"
test ! -e "$P/Scripts/Hooks/F15DL_bullseye.lua" && test -f "$P/Scripts/Hooks/DCS-SRS-hook.lua" && echo "PASS bullseye hook removed, other hook kept"
test -f "$G/Scripts/Hooks/QuagglesInputCommandInjector.lua" && echo "PASS shared injector kept"
cat $T/export_before > $T/expected; printf -- '-- Tacview later\r\n' >> $T/expected
cmp -s "$P/Scripts/Export.lua" $T/expected && echo "PASS export restored byte-exact + later addition kept"
ls "$P/.F15DL-Package" | grep -q '^uninstalled_' && echo "PASS receipt archived"
echo "== 4 custom input conflict stops before changes"
mkdir -p "$(dirname "$JS")"; echo 'return {keyCommands={}}' > "$JS"
cp "$P/Scripts/Export.lua" $T/export_mid
if $PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out4 2>&1; then echo "FAIL conflict not detected"; else grep -q "Custom input commands already exist" $T/out4 && echo "PASS conflict detected"; fi
test ! -e "$P/Mods/tech/F15C_DL/entry.lua" && cmp -s "$P/Scripts/Export.lua" $T/export_mid && echo "PASS nothing changed on conflict"
rm "$JS"
echo "== 5 failure mid-install rolls back"
rm "$G/Scripts/Hooks/QuagglesInputCommandInjector.lua"
mkdir -p "$P/Mods/tech/F15C_DL"; echo blocker > "$P/Mods/tech/F15C_DL/export"   # a file where a folder must go
if $PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out5 2>&1; then echo "FAIL install should fail"; else echo "PASS install failed as forced"; fi
test ! -e "$P/Mods/tech/F15C_DL/entry.lua" && test ! -e "$P/Mods/tech/F15C_DL/Cockpit/Scripts/config.lua" && test ! -e "$KB" && echo "PASS copied files rolled back"
cmp -s "$P/Scripts/Export.lua" $T/export_mid && echo "PASS export untouched after rollback"
test ! -e "$G/Scripts/Hooks/QuagglesInputCommandInjector.lua" && echo "PASS injector rollback"
test ! -e "$P/.F15DL-Package/install.json" && echo "PASS no receipt after rollback"
echo "== 6 tampered package rejected"
rm "$P/Mods/tech/F15C_DL/export"
cp $T/pkg/SavedGames/Mods/tech/F15C_DL/entry.lua $T/entry_good
echo "-- tamper" >> $T/pkg/SavedGames/Mods/tech/F15C_DL/entry.lua
if $PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out6 2>&1; then echo "FAIL tamper"; else grep -q "integrity check failed" $T/out6 && echo "PASS tampered package rejected"; fi
cp $T/entry_good $T/pkg/SavedGames/Mods/tech/F15C_DL/entry.lua
if [ "$F15_HAVE_OLD" = 1 ]; then
echo "== 7 upgrade 0.9.0 -> $VERSION keeps calibration"
cp -r $OLD/f15_090/F15C_DL_v0.9.0_Release $T/old090; patch_pkg $T/old090
$PW -NoProfile -File $T/old090/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | grep -q "Installed F-15C DL 0.9.0" && echo "PASS 0.9.0 installed"
printf 'F15DLCAL1\r\nX 0.001\r\nEND\r\n' > "$P/Config/F15C_DL_calibration.txt"; cp "$P/Config/F15C_DL_calibration.txt" $T/cal_before
if $PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out7 2>&1; then echo "FAIL upgrade over old version"; else grep -q "Another packaged version is installed" $T/out7 && echo "PASS direct upgrade refused, nothing changed"; fi
grep -q 'version = "0.9.0"' "$P/Mods/tech/F15C_DL/entry.lua" && echo "PASS 0.9.0 still intact after refusal"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$P/Mods/tech/F15C_DL/entry.lua" && echo "PASS 0.9.0 removed by the $VERSION uninstaller"
$PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | grep -q "Installed F-15C DL $VERSION" && echo "PASS $VERSION installed"
grep -q "version = \"$VERSION\"" "$P/Mods/tech/F15C_DL/entry.lua" && test -f "$P/Scripts/Hooks/F15DL_bullseye.lua" && echo "PASS $VERSION files in place"
cmp -s "$P/Config/F15C_DL_calibration.txt" $T/cal_before && echo "PASS calibration kept across upgrade"
test "$(grep -c 'BEGIN F15DL DATALINK' "$P/Scripts/Export.lua")" = 1 && echo "PASS single export block after upgrade"
grep -q "32414" "$KB" && grep -q "32414" "$JS" && grep -q "32443" "$KB" && grep -q "32443" "$JS" && ! grep -q "32444" "$KB" && test "$(grep -c 'down=' "$KB")" = 19 && echo "PASS 19-command input tables (SIT + HMD) at F-15C/Input/<device>"
echo "== 8 upgrade 0.9.1 (+ hand-placed tables, as fixed on a real install) -> $VERSION"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
cp -r $OLD/f15_091/F15C_DL_v0.9.1_Release $T/old091; patch_pkg $T/old091
$PW -NoProfile -File $T/old091/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | grep -q "Installed F-15C DL 0.9.1" && echo "PASS 0.9.1 installed"
test -f "$P/InputCommands/F-15C/Input/f-15c/keyboard/default.lua" && test ! -e "$KB" && echo "PASS 0.9.1 left its tables one level too deep"
mkdir -p "$(dirname "$KB")" "$(dirname "$JS")"
cp "$P/InputCommands/F-15C/Input/f-15c/keyboard/default.lua" "$KB"; cp "$P/InputCommands/F-15C/Input/f-15c/joystick/default.lua" "$JS"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$P/InputCommands/F-15C/Input/f-15c/keyboard/default.lua" && test -f "$KB" && echo "PASS 0.9.1 removed, hand-placed tables untouched"
$PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out8 2>&1 && grep -q "Installed F-15C DL $VERSION" $T/out8 && echo "PASS $VERSION installs over hand-placed 0.9.1 tables (known F15DL table, no conflict)"
cmp -s "$KB" $T/pkg/SavedGames/InputCommands/F-15C/Input/keyboard/default.lua && grep -q "pressed=32417" "$KB" && echo "PASS keyboard table replaced by the $VERSION table"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$KB" && test ! -e "$JS" && echo "PASS uninstall removes the replaced old tables instead of restoring them"
echo "== 9 forced failure with an old F15DL table present restores it byte-exact"
mkdir -p "$(dirname "$KB")"; cp $T/old091/SavedGames/InputCommands/F-15C/Input/f-15c/keyboard/default.lua "$KB"; cp "$KB" $T/kb_old
mkdir -p "$P/Mods/tech/F15C_DL"; echo blocker > "$P/Mods/tech/F15C_DL/export"
if $PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out9 2>&1; then echo "FAIL install should fail"; else echo "PASS install failed as forced"; fi
cmp -s "$KB" $T/kb_old && echo "PASS old table restored after rollback"
rm "$P/Mods/tech/F15C_DL/export"
echo "== 10 upgrade 0.9.3 -> $VERSION keeps calibration and user files"
cp -r $OLD/f15_093/F15C_DL_v0.9.3_Release $T/old093; patch_pkg $T/old093
$PW -NoProfile -File $T/old093/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | grep -q "Installed F-15C DL 0.9.3" && echo "PASS 0.9.3 installed"
printf 'return {format=2,x=0.001,y=0,depth=0,roll=0,pitch=0,yaw=0,width=0.1194,height=0.1251}\n' > "$P/Config/F15C_DL_calibration.lua"; cp "$P/Config/F15C_DL_calibration.lua" $T/cal93
echo 'return {options={aaa=true}}' > "$P/Mods/tech/F15C_DL/threat_user.lua"
echo 'return {scan_min=10}' > "$P/Mods/tech/F15C_DL/export_user.lua"
if $PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out10 2>&1; then echo "FAIL direct install over 0.9.3"; else grep -q "Another packaged version is installed" $T/out10 && echo "PASS direct install over 0.9.3 refused, nothing changed"; fi
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$P/Mods/tech/F15C_DL/entry.lua" && test -f "$P/Mods/tech/F15C_DL/threat_user.lua" && test -f "$P/Mods/tech/F15C_DL/export_user.lua" && echo "PASS 0.9.3 removed by the $VERSION uninstaller, user files kept"
$PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | grep -q "Installed F-15C DL $VERSION" && echo "PASS $VERSION installed over the remaining user files"
grep -q "version = \"$VERSION\"" "$P/Mods/tech/F15C_DL/entry.lua" && test -f "$P/Mods/tech/F15C_DL/export/world.lua" && echo "PASS $VERSION files in place (export/world.lua)"
cmp -s "$P/Config/F15C_DL_calibration.lua" $T/cal93 && grep -q scan_min "$P/Mods/tech/F15C_DL/export_user.lua" && grep -q aaa "$P/Mods/tech/F15C_DL/threat_user.lua" && echo "PASS calibration and user files kept across upgrade"
cmp -s "$KB" $T/pkg/SavedGames/InputCommands/F-15C/Input/keyboard/default.lua && cmp -s "$JS" $T/pkg/SavedGames/InputCommands/F-15C/Input/joystick/default.lua && echo "PASS input tables in place (same commands as 0.9.3)"
test "$(grep -c 'BEGIN F15DL DATALINK' "$P/Scripts/Export.lua")" = 1 && echo "PASS single export block after upgrade"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$P/Mods/tech/F15C_DL/entry.lua" && test ! -e "$P/Mods/tech/F15C_DL/export/world.lua" && test -f "$P/Mods/tech/F15C_DL/export_user.lua" && echo "PASS $VERSION uninstall removes its files and keeps user files"
echo "== 11 hand-placed 0.9.3/0.9.4 tables (no receipt) -> $VERSION"
mkdir -p "$(dirname "$KB")" "$(dirname "$JS")"
cp $OLD/f15_093/F15C_DL_v0.9.3_Release/SavedGames/InputCommands/F-15C/Input/keyboard/default.lua "$KB"
cp $OLD/f15_093/F15C_DL_v0.9.3_Release/SavedGames/InputCommands/F-15C/Input/joystick/default.lua "$JS"
test "$(sha256sum "$KB" | cut -c1-16)" = "22268b88bb6f050d" && echo "PASS tables are the 0.9.3/0.9.4 tables (as installed on the user's machine)"
$PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out11 2>&1 && grep -q "Installed F-15C DL $VERSION" $T/out11 && echo "PASS $VERSION installs over 0.9.4 tables (known F15DL table, no conflict)"
cmp -s "$KB" $T/pkg/SavedGames/InputCommands/F-15C/Input/keyboard/default.lua && grep -q "32443" "$JS" && ! grep -q "32444" "$JS" && echo "PASS tables replaced by the 19-command tables"
test -f "$P/Mods/tech/F15C_DL/Cockpit/Scripts/Systems/hmd_device.lua" && test -f "$P/Mods/tech/F15C_DL/Cockpit/Scripts/Indicator/hmd_page.lua" && test -f "$P/Mods/tech/F15C_DL/export/pose.lua" && test -f "$P/Mods/tech/F15C_DL/export/hmd.lua" && echo "PASS HMD files in place"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$KB" && test ! -e "$JS" && test ! -e "$P/Mods/tech/F15C_DL/Cockpit/Scripts/Systems/hmd_device.lua" && echo "PASS uninstall removes the HMD files and the replaced tables"
echo "== 12 upgrade 0.9.6 -> $VERSION (installed package, then hand-placed 0.9.5/0.9.6 tables)"
cp -r $OLD/f15_096/F15C_DL_v0.9.6_Release $T/old096; patch_pkg $T/old096
$PW -NoProfile -File $T/old096/Install.ps1 -SavedGamesDcs $P -DcsInstall $G | grep -q "Installed F-15C DL 0.9.6" && echo "PASS 0.9.6 installed"
if $PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out12 2>&1; then echo "FAIL direct install over 0.9.6"; else grep -q "Another packaged version is installed" $T/out12 && echo "PASS direct install over 0.9.6 refused, nothing changed"; fi
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$P/Mods/tech/F15C_DL/entry.lua" && test ! -e "$KB" && echo "PASS 0.9.6 removed by the $VERSION uninstaller"
mkdir -p "$(dirname "$KB")" "$(dirname "$JS")"
cp $T/old096/SavedGames/InputCommands/F-15C/Input/keyboard/default.lua "$KB"
cp $T/old096/SavedGames/InputCommands/F-15C/Input/joystick/default.lua "$JS"
test "$(sha256sum "$KB" | cut -c1-16)" = "90a6c194bc19b3bf" && echo "PASS tables are the 0.9.5/0.9.6 tables"
$PW -NoProfile -File $T/pkg/Install.ps1 -SavedGamesDcs $P -DcsInstall $G >$T/out12b 2>&1 && grep -q "Installed F-15C DL $VERSION" $T/out12b && echo "PASS $VERSION installs over 0.9.6 tables (known F15DL table, no conflict)"
cmp -s "$KB" $T/pkg/SavedGames/InputCommands/F-15C/Input/keyboard/default.lua && ! grep -q "32444" "$KB" && echo "PASS AIM-9 cue binding gone"
$PW -NoProfile -File $T/pkg/Uninstall.ps1 -SavedGamesDcs $P | tail -1
test ! -e "$KB" && test ! -e "$JS" && echo "PASS uninstall removes the replaced 0.9.6 tables instead of restoring them"
else echo "SKIP 7-12: older release folders not found under $OLD"; fi
