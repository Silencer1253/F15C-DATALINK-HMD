# Changelog

Newest first. This file is the full history; the player guides in the release (`pkg/安装使用说明.md`, `pkg/User_Guide.md`) describe the current version only.

## 1.1.0 (2026-12-12)

HMD easier to read, and a range scale that follows the HUD.

- Size: every HMD symbol, character and data-block position 1.3 times larger (hmd_config `scale`; world-fixed symbols still point at their targets), lines 1.8 mrad (was 1.5).
- Colour: the green of ED's F-16C HUD (`materials["HUD"] = {2, 255, 20, 385}`), lines at luminosity 385, brighter than 255 in daylight; characters at 255. Was a paler 70, 255, 110 at 255. `scale`, `stroke`, `color_r/g/b`, `brightness` and `text_brightness` can be set in hmd_user.lua (clamped, whole numbers for the colour).
- Range scale as on FC3's HUD (F-15C flight manual): the top is the radar's range setting (`LoGetSightingSystemInfo().scale.distance`), 10 NM with an AIM-9; marks beyond the top are not drawn. `dlz_scale_mode = 0` brings back the automatic scale (1.15 x RAERO). DIAG row SCALE / SRC. The guides now describe Rpi and Rtr as the manual does (Rpi: non-manoeuvring target with the current steering; Rtr: turn and run) and say which marks the HUD itself draws (Rpi, Rtr, Rmin; Raero only on the HMD).
- Missile times: a shot that FC3 puts inside RAERO is no longer given up at the 120 s flight-time cap. High and fast, long shots take the RAERO-calibrated flyout longer than that, so the HMD showed no time before launch and "--" after it (RAERO 75 NM at 45,000 ft and Mach 1.6: nothing from 63 NM on). The cap is now the flight to RAERO plus 3 s, about 1 NM past it (at most 240 s).
- Logging: `launch zone fields` once (every field of FC3's zone table, its lock record wrapper and the sight table, to find any further number FC3 hands out); `range bar scale` when its source changes; `range bar data` every 10 s while the bar shows (own altitude and Mach, target range and closure, the four ranges, scale, shoot cue); the radar range in `launch zone data present`. Status line DLZ2 (adds the radar range).
- Tests: hmd_settings (defaults, limits, data-only user file), size and colour of the page elements, range-scale sources, long shots in the missile model; the offline HMD renderer draws the symbology as light added to the sky (`HMD_BG=day` for a daytime sky). Upgrading from 1.0.0: run the new package's Uninstall.cmd, then Install.cmd.

## 1.0.0 (2026-11-27)

First stable release, functionally the same as 0.9.12. Version number 1.0.0 in the plugin declaration, the cockpit and export log lines, the DIAG titles and the package name; developer name in the DCS plugin list; the installer's closing hint now says alignment is rarely needed (the screen pose has come from the cockpit model since 0.9.3). Documentation: the Chinese guide rewritten for the current version (version history moved here, upgrade notes condensed), an English guide added (`pkg/User_Guide.md`, shipped as .md/.html/.txt), an English README (`README.en.md`), README_FIRST.txt in Chinese and English, VERSION.txt shortened to the current release. README images re-rendered without a version in their captions. Upgrading from 0.9.x: run the new package's Uninstall.cmd, then Install.cmd (bindings, alignment file and *_user.lua files are kept)

## 0.9.12

HMD in the Modern F-15E A/A layout (from its user guide screenshots): boxed airspeed with alpha below, boxed altitude (thousands large, the rest small), boxed aircraft heading on top and line-of-sight heading at the bottom; lower left weapon (A/M/S + count + variant letter, e.g. A4C) with radar mode, Mach, G and highest G; lower right target range, time line and bullseye-to-ownship; the launch zone scale right of centre with its half-scale value and the closure (kt) beside the target caret; ASE circle with an AIM-120 selected (dashed without, solid with a lock), small cross otherwise; shoot cue as a star under the TD box. TWS volleys: the F-15C's dcs.log (0.9.11) showed every TWS-designated record with flags 0x08 and the list order unchanged after launches, while FC3's HUD steps to the next designated target after each AIM-120 launch (first after the last); the current target now steps the same way at each launch seen in the payload counts (export/missiles.lua), so the range scale, TD box, lower-right block and the SIT primary follow the HUD. Missile times (estimates, logged): before launch the time of flight for a launch now at the current target (n SEC); after launch, per target the seconds to impact of our earliest missile under its symbol and TD box (A once an AIM-120 is estimated active within 10 NM, -- in flight without an intercept), and for the current target n SEC flashing plus T n to active. Model: boost then drag ~ v^2, drag set per shot from FC3's RAERO for that shot and closure (end speed 350 m/s at RAERO), flown toward the predicted intercept against the target's present motion. A missile ends when its target leaves the world list (logged with the time since launch), 2 s after its estimated impact, or at its longest flight time. LoGetWorldObjects('ballistic') is probed and logged at the first two launches. The payload is now read every cycle; the weapon line gains a variant code (SIT accepts it)

## 0.9.11

Range bar, TD box and SIT primary target with several TWS-designated targets. FC3 marks a radar lock only with the TWS track bit (flags 0x20; the MiG-29 sensor dump shows it on a single STT lock), so with two or more designated targets 0.9.10 found no record with the STT bit 0x08 and had no primary target: the range bar, the HMD TD box and the SIT primary block went away until one target was left (0.9.10 multiplayer test: the bar present on the first TWS designation, missing at times). The primary is now the only record, else the only one with an STT bit, else the only one carrying a launch zone, else the first in FC3's list (designation order). The range bar now shows whenever FC3 hands out a launch zone for the primary (as the HUD scale), no longer also requiring a missile on LoGetPayloadInfo's CurrentStation. Logged: why the range bar is hidden (on change, not the HUD blanking) and a per-minute time split; lock lists with several records and the choice made; CurrentStation changes

## 0.9.10

Missile range bar on the HMD. With a locked target and an AIM-9/AIM-7/AIM-120 selected, a vertical scale right of the line of sight shows the launch zone FC3 computes for that missile and target - the numbers its HUD shows: RAERO (maximum range, longest tick), RPI (maximum range with probable intercept), RTR (no-escape zone, a bar from RMIN), RMIN (shortest tick) - with the target range caret and SHOOT while the sight authorises a launch (LaunchAuthorized). Scale 5/10/20/40/80/160 NM, at least 1.15 x RAERO, stepping down only with 5 % to spare. Exported as a DLZ1 line from the DLZ table FC3 keeps beside the locked-target record (seen in the MiG-29 sensor dump: RAERO, RPI, RTR, RMIN); first zone and a 10 s lock without one are logged. Hidden without lock, missile or zone, inside the HUD, and when the status data is older than 1 s (now also the target block). Position settable in hmd_user.lua (dlz_x, dlz_y, dlz_height); raw values on DIAG

## 0.9.9

Page size. The connectors' area (119.4 x 125.0 mm) is smaller than the PACS glass: the 0.9.7 cockpit screenshot showed glass 4.7 mm left, 6.7 mm right and 2.8 mm above the page. The page is now laid out on the glass, 130.8 x 127.9 mm, centre 1.0 mm right and 1.4 mm up the screen plane; content about 7 % larger; the black background reaches 8 mm further on every side, behind the bezel (the screenshot shows the bezel in front of the page: its rounded corners cut the page), so no glass shows when the head moves.

## 0.9.8

Text width. On the SIT and the HMD every text came out about twice as wide as Arial in DCS (screenshots of 0.9.7): DCS draws font_arial_17 with an em 0.94 x the stringdefs height high but 3.24 x the stringdefs width wide, so width = 0.56 x height (used since 0.9.0) stretched it. Width now 0.30 x height on both pages (normal Arial shape, heights unchanged); this also ends the overlaps in the SIT bottom-left corner (C120 running into F60, M0 into S4) and in the bearing/range readouts, and keeps RDR inside its box. Target type letters 0.034 DU apart (was 0.040). Nothing else changed

## 0.9.7

Radar cursor on the SIT. In RWS/TWS the radar acquisition cursor (TDC) is drawn where it lies on the SIT (two bars as on the radar display) with the altitude coverage beside it, and the track next to the cursor on the B-scope is ringed; with nothing locked the target block shows that track (CRSR label, identity, type, altitude, ground speed, bearing/range from ownship and bullseye). TDC range convention (centred or bottom-based) taken from the altitude coverage span, cursor locks and negative TDC values, logged; radar trace extended (Logs/F15DL_radar_trace.tsv). HMD view pose written as a record stream: one handle kept open, records appended and flushed, two files rotated every 32 records (Logs/F15DL_pose_v2a.txt / _v2b.txt), followed by the cockpit through a kept-open read handle; falls back to reopening on either side (file handle methods, read-back, missed records logged). AIM-9 head cue removed: the Flaming Cliffs F-15C never reacts to the generic IR seeker parameters (no seeker readback in any field log); command 32444, seeker circle and IR DIAG rows gone; 19 commands

## 0.9.6

HMD view pose transport fixed. In DCS 2.9.31 the 0.9.5 export left Logs/F15DL_pose_v1.txt empty (the kept-open write never succeeded and the error was not logged), so the HMD had no world-fixed symbols. The writer now verifies the kept-open handle by reading the record back and otherwise writes each record by reopening the file; the record carries the writer mode; the cockpit reader reopens the file each update and keeps a handle only while the export side does, giving it up on any error or a stale record; errors, modes and per-minute pose statistics go to dcs.log; first reception of the simulator head angles 2142/2143 is logged; the AIM-9 cue also works from 2142/2143 alone; distinct export install line

## 0.9.5

Helmet display (HMD) modelled on the Modern F-15E HMD: HELMET indicator with aiming cross, airspeed/AOA, altitude, aircraft and line-of-sight heading, radar mode, Mach, G, target range/closure, selected missile; world-fixed contacts (own radar solid, datalink dotted; hostile/friendly/unknown/flight member), TD box on the locked target, locator line and angle off the line of sight, AIM-9 seeker circle; data blocks blank through the HUD; range 10-80 NM, declutter, DIAG page; per-frame view pose from LoGetCameraPosition (Logs/F15DL_pose_v1.txt, fixed 256-byte record rewritten in place); HMD contact section @M in the data file; experimental AIM-9 head cue (generic IR seeker parameters), off by default, single player only (session flag from the bullseye hook); 5 new commands 32440-32444 on device 111

## 0.9.4

Multiplayer performance. The full world object list (LoGetWorldObjects) is read every 1-20 s instead of every 0.1 s, the interval scaled to its measured cost, and sorted out over the following frames; between scans the nearest aircraft/ships are refreshed by id (nearest 40 at 5 Hz, next 80 about 1 Hz) and the nearest 16 SAM sites re-checked every 2 s; one combined data file Logs/F15DL_data_v2.txt instead of four; cockpit side skips unchanged data and writes parameters only on change; fewer draw calls for lines and rings; bullseye hook reads the mission 15 s after start; optional export_user.lua (scan_min, world=false); perf lines in dcs.log once a minute

## 0.9.3

Screen pose and size from the cockpit model connectors MFD-PLASHKA-*; CAL keys step on press and repeat only while held (no key-up dependency); SIZE item changes width/height (applied at the next cockpit load); DEPTH item; calibration saved as Config/F15C_DL_calibration.lua (older .txt ignored); installer replaces earlier F15DL input tables

## 0.9.2

Input tables moved to InputCommands/F-15C/Input/keyboard and joystick (DCS 2.9.31 F-15C input layout)

## 0.9.1

F-15E style SIT page, SAM/ship threat rings, route, bullseye and bearing/range readouts, THRT and CENTERED/DECENTERED commands

## 0.9.0

First version: the radar and datalink picture drawn over the F-15C PACS display, ported from the MiG-29S SA 0.9.4 mod (same export -> cockpit device -> 3D overlay design).
