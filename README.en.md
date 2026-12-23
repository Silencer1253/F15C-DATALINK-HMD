# F-15C DL

[中文](README.md) | **English**

A mod for the Flaming Cliffs F-15C in DCS World: F-15E-style formats on the lower-left PACS display (SIT datalink page, a TSD over DCS's own charts, an ARMT stores page; clickable buttons), RWR, ADI and ENG pages on the upper-right IEWS display, a BMS-look VSD with the datalink picture on the upper left, and a helmet display (HMD) modelled on the Modern F-15E. Lua only and the standard Export API: no game files changed, no unsafe API, so no red shield in multiplayer.

![SIT page](docs/sit_page.png)

![Upper-right IEWS display: RWR, ADI and ENG pages](docs/iews_pages.png)

![Upper-left VSD (plugin VSD option): datalink picture, radar only](docs/vsd_page.png)

![HMD (F-15E layout, after a 3-missile TWS volley)](docs/hmd_f15e_style.png)

The pictures are renders from the offline simulator (bezels and buttons are illustrative), not game screenshots.

## Features

**PACS display (lower-left MPCD)**
- The 20 buttons around the display can be clicked (F-15E numbering); the bottom three switch between the ARMT, SIT and TSD formats.
- TSD: every SIT symbol over the theatre's 1:1,000,000 charts, heading up, with range ring, north pointer, heading box and map brightness. The charts are read from the player's own game folder when the cockpit loads (DCS's Raster Charts); the mod ships no map files.
- ARMT: a 1:1 copy of FC3's own PACS weapon page (manual Figure 23): pylon tanks, gun rounds, countermeasures, and the status and type of the eight missile stations.

**SIT page**
- Own radar and datalink contacts: hostile, friendly, unknown, flight members and ships; solid when your own radar sees them too, dashed when only the datalink does; altitude and heading shown.
- SAM threat rings, the route, the bullseye and bearing/range readouts; compass rose, ranges 5-320 NM.
- The radar cursor (TDC) drawn on the SIT with the altitude coverage at the cursor, to find datalink contacts on the radar display.
- Primary target block (identity, type, altitude, ground speed), plus chaff, flare and missile counts.

**Helmet display (HMD, after the Modern F-15E A/A page)**
- Contact symbols fixed on the targets' real directions; TD box on the current target (a star below it = shoot cue) and a locator arrow when it is out of view; boxed airspeed, altitude and heading, weapon/Mach/G at the lower left, range/time/bullseye at the lower right; ASE circle with an AIM-120 selected.
- Missile range scale: maximum range, probable-intercept range, no-escape zone, minimum range, target range and closure, taken from the launch zone FC3 computes for the selected missile and target, with target range and closure from the radar and the radar's range setting as the top of the scale - the same as the HUD. In a TWS volley it steps to the next designated target with the HUD after each launch.
- Missile times (estimates): before launch, the time of flight if fired now; after launch, the estimated seconds to impact under each target engaged (A once the AIM-120 is active). The Export API cannot see missiles in flight, so these come from the launch time, the target's motion and a missile model calibrated to FC3's maximum range.
- Data blocks blank while you look through the HUD; the whole HMD blanks while you look down at the instruments.
- 1.5 times larger by default, in the same green as the FC3 HUD and drawn the same way (green light added to the view), thicker lines and bold characters; size, colour and brightness can be set in hmd_user.lua.

**HUD filter** (option, on by default): a dark half-transparent sheet in front of the HUD glass darkens the sky behind it, so the HUD symbols are clearer.

**Upper-right IEWS display** (option, on by default; the stock TEWS can be chosen instead)
- The display comes from the F-15J IEWS cockpit mod by Misuta-T (used with permission); its buttons switch between RWR, ADI and ENG.
- RWR page (F-15E TEWS style): DCS's own RWR codes, colours for search / lock / missile guidance, airborne hat, priority diamond, flashing LAUNCH, chaff and flare counts. Needs the server to allow sensor export.
- ADI page (F-15E ADI style): heading tape with the steerpoint bearing, airspeed, angle of attack (in the HUD's cockpit units), altitude, vertical velocity, striped attitude ball, bank scale, turn needle and slip ball.
- ENG page (F-15E ENGINE style): RPM, temperature, fuel flow, nozzle position and oil pressure of both engines, and the range and time left at the present fuel flow and ground speed.

**Upper-left VSD** (option, three choices)
- Housing in the look of the Falcon BMS F-15C VSD (texture drawn for this plugin, no BMS file used).
- Default: FC3's own radar picture in its window (launch zone and missile times agree with the HUD), with the datalink targets as a transparent layer on top, placed on the plane FC3 draws its VSD on and aligned to FC3's B-scope.
- Datalink targets in the F-15E style: friendly green circle, hostile red triangle, unknown yellow square, dashed until locked, solid when locked, a star for the primary target, altitude above, aircraft type below.
- Or the plugin's own VSD (after the F-15C VSD manual: B-scope grid, windows 1-4, BIT window, scan limits, antenna position, altitude coverage, horizon, launch zone and ASE circle), or FC3's display as it is.

**Installer**: CMD / PowerShell, one-click install and uninstall with backups and rollback on failure; other mods' Export.lua content and your existing bindings are kept. The key commands are added to the game's controls through the Quaggles Input Command Injector.

## Download and install

Download `F15C_DL_v2.0.0_Release.zip` from the [Releases](https://github.com/Silencer1253/F15C-DATALINK-HMD/releases) page, extract the whole zip and run `Install.cmd`. Upgrading from an earlier version (1.x or 0.9.x): run the new package's `Uninstall.cmd` first, then `Install.cmd`. If you have the original F-15J IEWS mod, disable it: this mod brings its own IEWS display.

Installation, key bindings, alignment, reading the pages and troubleshooting are in the [User Guide](pkg/User_Guide.md) (the release package also has it as HTML and TXT). Chinese guide: [安装使用说明](pkg/安装使用说明.md). Change history: [CHANGELOG.md](CHANGELOG.md).

## Data sources and limits

- When the server allows object export, all aircraft in the world are used, by coalition, to simulate a datalink picture (L16); otherwise only your own radar contacts are shown (RDR ONLY). The mod never gets around the server's export permissions. This is a simulation, not the real F-15C FDL / Link 16.
- The RWR page needs sensor export; the ARMT page, the TSD map position and the ENG page's engine and fuel data need ownship export. Single player allows both.
- The TSD map takes about 330 MB of video memory; it can be switched off in the options.
- Flaming Cliffs F-15C only; not for the F-15E or other mods that reuse the F-15C cockpit.

## Credits

### F-15J Cockpit

The cockpit included in this mod is the work of **Misuta-T**. It is integrated and redistributed here with the author's permission.

- **Original mod:** [F-15J Cockpit Mod for FC3 F-15C](https://files.digitalcombatsimulator.com/en/files/3350714/)
- **Author:** Misuta-T

All credit for the cockpit belongs to the original author. If you would like to reuse the cockpit in your own project, please contact Misuta-T or refer to the original download page.

Many thanks to Misuta-T for kindly allowing its use in this project!

## Building from source

```
pip install markdown
python3 build.py
```

The output is `build/F15C_DL_v<version>_Release/` and a `.zip` of the same name, identical to the package on the Releases page.

Offline checks (Linux): `bash tests/run_all.sh`. Needs lua5.1, luac5.1 and python3 (with numpy); the installer checks also need PowerShell 7 (`pwsh`). Steps whose inputs are not in the repository show SKIP (geometry read from the cockpit model, older release packages).

## Repository layout

| Path | Contents |
| --- | --- |
| `src/SavedGames/Mods/tech/F15C_DL/` | The mod: export scripts (`export/`), cockpit devices and pages (`Cockpit/Scripts/`), options page (`Options/`) |
| `src/SavedGames/Scripts/Hooks/` | Saved Games hook: mission bullseye, single/multiplayer state |
| `src/SavedGames/InputCommands/` | Input tables (21 PACS commands, 4 HMD commands, 3 IEWS commands) |
| `pkg/` | Install and uninstall scripts, guides (Chinese, English), version notes, test record |
| `third_party/quaggles/` | Quaggles Input Command Injector (MIT) |
| `third_party/f15j_iews/` | F-15J IEWS display model (with 20 PACS button boxes added) and textures, used with Misuta-T's permission |
| `tools/` | EDM reader and splicer (for the button boxes) |
| `tests/` | Simulations and checks that run the mod outside DCS |
| `docs/` | Pictures for the documentation |

## Third party and notices

- [Quaggles Input Command Injector](https://github.com/Quaggles/dcs-input-command-injector) 1.1.0, MIT licence (`third_party/quaggles/LICENSE`), unmodified.
- F-15J IEWS cockpit mod by Misuta-T (https://atd-x.com/): the IEWS display model and textures, integrated with the author's permission; please do not pass them on separately.
- The TSD map follows F15 DL 1.2, a modified build by a friend of the author, used with permission, and the ARMT planform takes the cyan of its weapons page.
- DCS World is a trademark of Eagle Dynamics SA. This project is not affiliated with Eagle Dynamics and contains none of its files (the TSD charts and the RWR code table are read at run time from the player's own game folder).
