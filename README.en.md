# F-15C DL

[中文](README.md) | **English**

A mod for the Flaming Cliffs F-15C in DCS World. It draws an F-15E-style SIT (situation) datalink page over the lower-left PACS display and adds a helmet display (HMD) modelled on the Modern F-15E. Lua only and the standard Export API: no game files changed, no unsafe API, so no red shield in multiplayer.

![SIT page](docs/sit_page.png)

![HMD (F-15E layout, after a 3-missile TWS volley)](docs/hmd_f15e_style.png)

Both pictures are renders from the offline simulator (the bezel is illustrative), not game screenshots.

## Features

**SIT page (PACS display)**
- Own radar and datalink contacts: hostile, friendly, unknown, flight members and ships; solid when your own radar sees them too, dashed when only the datalink does; altitude and heading shown.
- SAM threat rings, the route, the bullseye and bearing/range readouts; compass rose, ranges 5-320 NM.
- The radar cursor (TDC) drawn on the SIT with the altitude coverage at the cursor, to find datalink contacts on the radar display.
- Primary target block (identity, type, altitude, ground speed), plus chaff, flare and missile counts.

**Helmet display (HMD, after the Modern F-15E A/A page)**
- Contact symbols fixed on the targets' real directions; TD box on the current target (a star below it = shoot cue) and a locator arrow when it is out of view; boxed airspeed, altitude and heading, weapon/Mach/G at the lower left, range/time/bullseye at the lower right; ASE circle with an AIM-120 selected.
- Missile range scale: maximum range, probable-intercept range, no-escape zone, minimum range, target range and closure, taken from the launch zone FC3 computes for the selected missile and target, with target range and closure from the radar and the radar's range setting as the top of the scale - the same as the HUD. In a TWS volley it steps to the next designated target with the HUD after each launch.
- Missile times (estimates): before launch, the time of flight if fired now; after launch, the estimated seconds to impact under each target engaged (A once the AIM-120 is active). The Export API cannot see missiles in flight, so these come from the launch time, the target's motion and a missile model calibrated to FC3's maximum range.
- Data blocks blank while you look through the HUD; the whole HMD blanks while you look down at the instruments.
- 1.3 times larger by default, in the green and brightness of ED's F-16C HUD for daylight; size, colour and brightness can be set in hmd_user.lua.

**Installer**: CMD / PowerShell, one-click install and uninstall with backups and rollback on failure; other mods' Export.lua content and your existing bindings are kept. The key commands are added to the game's controls through the Quaggles Input Command Injector.

## Download and install

Download `F15C_DL_v1.1.0_Release.zip` from the [Releases](https://github.com/Silencer1253/F15C-DATALINK-HMD/releases) page, extract the whole zip and run `Install.cmd`. Upgrading from an earlier version (1.0.0 or 0.9.x): run the new package's `Uninstall.cmd` first, then `Install.cmd`.

Installation, key bindings, alignment, reading the pages and troubleshooting are in the [User Guide](pkg/User_Guide.md) (the release package also has it as HTML and TXT). Chinese guide: [安装使用说明](pkg/安装使用说明.md). Change history: [CHANGELOG.md](CHANGELOG.md).

## Data sources and limits

- When the server allows object export, all aircraft in the world are used, by coalition, to simulate a datalink picture (L16); otherwise only your own radar contacts are shown (RDR ONLY). The mod never gets around the server's export permissions. This is a simulation, not the real F-15C FDL / Link 16.
- Flaming Cliffs F-15C only; not for the F-15E or other mods that reuse the F-15C cockpit.
- What has and has not been verified in DCS: see the FIELD and NOT DONE entries in [pkg/PACKAGE_CHECKS.txt](pkg/PACKAGE_CHECKS.txt).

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
| `src/SavedGames/Mods/tech/F15C_DL/` | The mod: export scripts (`export/`), cockpit devices and pages (`Cockpit/Scripts/`) |
| `src/SavedGames/Scripts/Hooks/` | Saved Games hook: mission bullseye, single/multiplayer state |
| `src/SavedGames/InputCommands/` | Input tables (15 SIT commands, 4 HMD commands) |
| `pkg/` | Install and uninstall scripts, guides (Chinese, English), version notes, test record |
| `third_party/quaggles/` | Quaggles Input Command Injector (MIT) |
| `tests/` | Simulations and checks that run the mod outside DCS |
| `docs/` | Pictures for the documentation |

## Third party and notices

- [Quaggles Input Command Injector](https://github.com/Quaggles/dcs-input-command-injector) 1.1.0, MIT licence (`third_party/quaggles/LICENSE`), unmodified.
- DCS World is a trademark of Eagle Dynamics SA. This project is not affiliated with Eagle Dynamics and contains none of its files.
