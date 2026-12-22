# F-15C DL 2.0.0 Installation and User Guide

F-15C DL is a mod for the Flaming Cliffs F-15C in DCS World:

- **Three formats on the PACS display (lower-left MPCD)**: an F-15E-style SIT (situation) page with own radar and datalink contacts, SAM threat rings, the route and the bullseye; a TSD page with the same symbols over the theatre's aeronautical charts; and an ARMT page with the stores on each station. The buttons around the display are clickable.
- **IEWS display (upper right)**: the TEWS is replaced by the display of the F-15J IEWS cockpit mod (the stock TEWS can be chosen in the options); its buttons switch between RWR, ADI and ENG pages, all drawn after the F-15E MPD formats.
- **VSD (upper left)**: the radar display gets a BMS-style housing; FC3's own radar picture shows in its window with the datalink picture laid over it in the F-15E style. The options also offer the plugin's own VSD, or FC3's display as it is.
- **Helmet display (HMD)**: laid out after the Modern F-15E HMD, with contact symbols, a TD box, a locator arrow, flight data, a missile range scale and missile times.

The mod uses only Lua and the standard DCS Export API: no game files are modified, no unsafe API is needed, and it does not cause a red shield in multiplayer. It only draws; the aircraft and its weapons behave exactly as before.

- **Aircraft**: the Flaming Cliffs F-15C (FC3 bundle or bought on its own). Not for the F-15E, and not for other mods that reuse the F-15C cockpit.
- **Version**: 2.0.0. What changed since 1.0 is listed under "What's new in 2.0" below; the full change history is in CHANGELOG.md on the project page.
- **Project page**: https://github.com/Silencer1253/F15C-DATALINK-HMD
- **Feedback**: if something goes wrong, send the author the relevant lines of your dcs.log as described in section 9 (see the project page above).
- **Third parties**: the IEWS display model and textures come from the F-15J IEWS cockpit mod by Misuta-T; the TSD map follows F15 DL 1.2, a modified build of this mod by a friend of the author (the ARMT planform also takes its cyan); both are used with their authors' permission (see THIRD_PARTY in the package).

## What's new in 2.0 (compared with 1.0)

**PACS display (lower left)**

- The 20 buttons around the display can be clicked, with their function written beside them; PB 6/7/8 at the bottom switch between the ARMT, SIT and TSD formats.
- The SIT page is laid out as the F-15E SIT: ownship low (DECENTERED) or centred (CENTERED) with the matching compass rose and range circles; the range and the bearing-range to the primary target at the top right, the primary target block at the top left, weapons remaining and gun rounds at the bottom left, chaff/flares and the bullseye readouts at the bottom right; the radar scan limits end on the range circle.
- New TSD page: every SIT symbol over DCS's own charts of the current theatre; the map can be switched off and its brightness set from 1 to 5.
- New ARMT page, after FC3's own PACS stores page: tanks on the wing and centre-line pylons, gun rounds, chaff/flares, and the status and type of the missile on each of the eight missile stations.
- PACS text 1.6 times larger, close to the size of the HUD's; adjustable with `pacs_text` in geometry_user.lua.

**IEWS display (upper right, new)**

The upper-right TEWS is replaced by the display of the F-15J IEWS cockpit mod (the stock TEWS can be chosen in the options). Its buttons can be clicked to switch between three pages:

- RWR page, as the F-15E TEWS page: a compass rose turning with magnetic heading, DCS's own RWR codes, white for search, yellow for lock, flashing red for missile guidance; the ECM (jammer) status at the top left.
- ADI page, as the F-15E ADI page: heading tape with the steerpoint bearing, airspeed and AOA, altitude and vertical velocity, attitude ball, bank scale, turn needle and slip ball.
- ENG page, as the F-15E ENGINE page: RPM, temperature, fuel flow, nozzle position and oil pressure of both engines, and the range and time left at the present fuel flow and ground speed.

**VSD (upper left, new)**

- The radar display gets a BMS-style housing; FC3's own radar picture shows in its window, with the datalink targets laid over it in the F-15E style.
- The options also offer the plugin's own VSD, or FC3's display as it is.

**HUD filter (new)**

- A dark half-transparent sheet in front of the two HUD glasses darkens the sky behind the HUD, so the HUD symbols stand out; it can be turned off in the options.

**Helmet display (HMD)**

- 1.5 times larger by default, 2.4 mrad lines, bold characters.
- The colour of the FC3 HUD: like the HUD, green light added to the view.
- The missile range scale matches the HUD's range scale: its top is the radar's current range setting, a fixed 10 NM with an AIM-9; for a scale chosen from the maximum range, write `dlz_scale_mode = 0` in hmd_user.lua.
- Missile times also for long shots high and fast (missiles flying more than two minutes), up to 240 s.
- Angle of attack in the HUD's cockpit units (degrees + 10), so it reads the same as the HUD.
- The HMD is drawn after the plugin's other displays, so the VSD and the PACS no longer cover it.
- While you look through the HUD, the small centre cross blanks out together with the data blocks.
- Size, line width, colour, brightness, blending, edge and bold can be set in hmd_user.lua (section 7).

**Options and key bindings**

- New options page (Options > MODS > F-15C DL): right display, TSD map, radar display, HUD filter.
- New key bindings: ARMT / SIT / TSD formats directly, next format, TSD map on/off and brightness, the three IEWS pages and next page. Twenty-nine commands in all.

## 1. Installation

1. Right-click the ZIP and choose "Extract All", into a normal folder. Open the extracted `F15C_DL_v2.0.0_Release` folder and check that Install.cmd, Install.ps1, PackageTools.ps1, SavedGames and DCSWorld are side by side. Do not run the CMD from inside an archive program.
2. Close DCS and double-click `Install.cmd`.
3. The installer lists the "DCS user folder" (Saved Games) and "game installation folder" candidates it finds (from the Saved Games location, the DCS registry keys and your Steam libraries). Press Enter for the first entry, type a number for another one, or paste a full path. Section 2 explains the difference between the two folders.
4. The installer checks the hash of every file in the package, backs up every file it will replace, and only appends the mod's loader to the end of Export.lua. SRS, Tacview and other Export.lua content stays as it is.
5. If the game folder does not have the Quaggles Input Command Injector yet (the script that adds the key commands), the installer copies the bundled one into the game's Scripts/Hooks. An existing copy is always kept, never updated.
6. When you see `Installed F-15C DL 2.0.0`, start DCS, bind the keys (section 3) and check the picture position (section 4).

**Upgrading from an earlier version (1.x or 0.9.x)**: close DCS, run this package's `Uninstall.cmd` to remove the old version, then run `Install.cmd`. (Installing directly stops with "Another packaged version is installed" and changes nothing.) Key bindings, the alignment file and your own *_user.lua files are kept. Also:

- From 1.x: the PACS buttons can be clicked, so the new formats and the IEWS display work without new bindings. If you have the original F-15J IEWS mod installed, disable it first (section 5, "IEWS display").
- From 1.0: the HMD is now 1.5 times larger by default. Sizes you set yourself in hmd_user.lua (stroke, text and so on) are now multiplied by that factor too; write `scale = 1` for the 1.0 size (section 7).
- If you saved an alignment with 0.9.8 or earlier: the default picture size has changed since, so delete `Config/F15C_DL_calibration.lua` and have another look (section 4).
- From 0.9.4 or earlier: bind the 4 HMD commands (section 3).
- From 0.9.2 or earlier: the CAL left/right/up/down commands changed, so bind them again; from 0.9.0 also bind THRT and CENTERED/DECENTERED.

The installer does not touch your hardware bindings, does not modify autoexec.cfg or MissionScripting.lua, and does not enable any extra API permission.

**Common situations**:

- PowerShell reports an execution policy restriction: use Install.cmd. It sets the policy for that one process only and does not change your system policy.
- The game folder is write-protected by Windows: copy the Quaggles script by hand (section 2), or run Install.cmd as administrator (still choosing the DCS user folder you actually use).
- InputCommands already holds a different default.lua (you added F-15C commands with Quaggles yourself): the installer stops before changing any file. Merge the twenty-nine commands by hand as in section 2, step 3. Input tables from an earlier version of this mod that you placed by hand are recognised and simply replaced.
- Installing the same version again does not add a second Export.lua loader. The install record and the backups of the original files are in `.F15DL-Package` inside the DCS user folder; keep it.
- This mod can be installed together with the MiG-29S SA mod: folders, parameter names, log files, Export.lua blocks and install records are all separate, and both share one Quaggles.

You can also pass both folders to PowerShell directly:

```powershell
.\Install.ps1 -SavedGamesDcs "C:\Users\YourName\Saved Games\DCS" -DcsInstall "D:\SteamLibrary\steamapps\common\DCSWorld"
```

## 2. Manual installation

Two different folders are involved:

- **DCS user folder**: usually `%USERPROFILE%\Saved Games\DCS`; it can also be `DCS.openbeta`, `DCS.xxx` or a redirected Saved Games folder. Use the one actually in use, the one with Config and Logs in it.
- **Game installation folder**: the DCSWorld folder with bin, Scripts, Mods and so on; for Steam usually `SteamLibrary\steamapps\common\DCSWorld`.

| In the package | Goes to |
| --- | --- |
| SavedGames/Mods/tech/F15C_DL/ (with Shapes, Textures, Options) | DCS user folder/Mods/tech/ |
| SavedGames/Scripts/Hooks/F15DL_bullseye.lua | DCS user folder/Scripts/Hooks/ (reads the mission's bullseye) |
| SavedGames/InputCommands/F-15C/ and SavedGames/InputCommands/Flaming Cliffs/ | DCS user folder/InputCommands/ |
| DCSWorld/Scripts/Hooks/QuagglesInputCommandInjector.lua | Game installation folder/Scripts/Hooks/ |
| The complete block in Export-loader.txt | Appended to the end of DCS user folder/Scripts/Export.lua |

Notes:

- The mod folder name `F15C_DL` is a fixed path: do not rename it and do not nest it in another folder of the same name.
- The two Hooks folders are different places: F15DL_bullseye.lua goes into the DCS user folder's Scripts/Hooks (next to the SRS and Tacview hooks); Quaggles goes into the game installation folder's Scripts/Hooks.
- InputCommands holds two identical sets of input tables. Their paths must mirror the paths of the F-15C's own input files in the game (Quaggles matches on that):

| F-15C input file in the game | Matching file in this package |
| --- | --- |
| Mods/aircraft/F-15C/Input/keyboard/default.lua (DCS 2.9.31 and later) | InputCommands/F-15C/Input/keyboard/default.lua |
| Mods/aircraft/F-15C/Input/joystick/default.lua | InputCommands/F-15C/Input/joystick/default.lua |
| Mods/aircraft/Flaming Cliffs/Input/f-15c/keyboard/default.lua (older FC3 layout) | InputCommands/Flaming Cliffs/Input/f-15c/keyboard/default.lua |
| Mods/aircraft/Flaming Cliffs/Input/f-15c/joystick/default.lua | InputCommands/Flaming Cliffs/Input/f-15c/joystick/default.lua |

Install both sets: only the one matching your game layout takes effect, and the other does no harm. If DCS moves these files again, move the tables to the matching place by the same rule.

Steps:

1. Close DCS. Back up your Export.lua and any input file you are going to change.
2. Merge the contents of the package's SavedGames folder into the DCS user folder (Mods, Scripts/Hooks and InputCommands). This Mods is not the one in the game installation folder.
3. Where a default.lua already exists, merge only the twenty-nine commands from this package's keyCommands table into it and keep the existing entries; do not just paste two return tables together. PACS commands are 32400-32414 and 32421-32426 (the four CAL arrows also send held events 32417-32420) on device 110; HMD commands are 32440-32443 on device 111; IEWS display commands are 32470-32473 on device 112. Do not add a command twice.
4. If the game does not have Quaggles yet, put the script from DCSWorld/Scripts/Hooks into the game installation folder's Scripts/Hooks (not the Saved Games Scripts/Hooks).
5. Open DCS user folder/Scripts/Export.lua (create it if it does not exist) and append the complete block from Export-loader.txt to the end. Keep other mods' content, and do not add the F15DL block a second time.
6. Restart DCS and bind the keys.

Without F15DL_bullseye.lua everything else works; only the bullseye symbol and the bullseye bearing/range readouts are missing.
Quaggles upstream documentation: https://github.com/Quaggles/dcs-input-command-injector . The third-party author and the MIT licence are in the package's THIRD_PARTY folder.

## 3. Key bindings

Options > Controls > choose the F-15C, then search for `F-15C DL`, or find the categories `F-15C DL MPCD SIT`, `F-15C DL HMD` and `F-15C DL IEWS`.
The buttons of the PACS and IEWS displays can be clicked with the mouse (section 5); the bindings below are for those who prefer keys.

SIT page (category `F-15C DL MPCD SIT`):

| Command in the controls list | What it does |
| --- | --- |
| F-15C DL: Toggle SIT overlay (back to PACS) | Shows/hides the SIT overlay; hiding it shows the original PACS armament page |
| F-15C DL: Page SIT / DIAG | Switches between the SIT page and the diagnostics page |
| F-15C DL: Cycle range | Steps through the ranges |
| F-15C DL: Range increase (5-320 NM) | Next larger range |
| F-15C DL: Range decrease (5-320 NM) | Next smaller range |
| F-15C DL: Threat rings on/off (THRT) | Shows/hides SAM threat rings |
| F-15C DL: CENTERED / DECENTERED | Ownship in the centre / ownship low |
| F-15C DL: Format ARMT / Format SIT / Format TSD | Go straight to the ARMT / SIT / TSD format (as PB 6/7/8) |
| F-15C DL: Next format (ARMT / SIT / TSD) | Step through the three formats |
| F-15C DL: TSD map on/off | TSD map on or off (as PB 3 on the TSD) |
| F-15C DL: TSD map brightness | TSD map brightness, cycles 1-5 (as PB 4 on the TSD) |
| F-15C DL: CAL align mode on/off | Enters/leaves alignment mode (saves on leaving) |
| F-15C DL: CAL next item (MOVE/SIZE/DEPTH/ROT/TILT) | Selects the item to adjust |
| F-15C DL: CAL left / right / up / down | Alignment adjustment (four commands): a tap moves one step, holding repeats after 0.4 s and speeds up after 1.5 s, releasing stops at once |
| F-15C DL: CAL save | Saves the alignment now |
| F-15C DL: CAL reset offsets | Clears all offsets and restores the default size |

Bind at least: the overlay toggle, range increase/decrease and THRT. Bind the five alignment commands (align mode, next item, the arrows) only if you need to align; you can unbind them afterwards.
Ranges are 5/10/20/40/80/160/320 NM, 80 NM by default. Increase/decrease stop at the ends; Cycle range goes back to the first range after the last.
The defaults are DECENTERED, 80 NM and threat rings on. They return every time you enter the cockpit and are not saved.

HMD (category `F-15C DL HMD`):

| Command in the controls list | What it does |
| --- | --- |
| F-15C DL HMD: On / off | Turns the helmet display on/off (on every time you enter the cockpit) |
| F-15C DL HMD: Range cycle (10/20/40/80 NM) | Steps through the HMD contact range, 80 NM by default |
| F-15C DL HMD: Declutter (all / no datalink-only / minimum) | Declutter: everything, then without datalink-only contacts, then no contact symbols |
| F-15C DL HMD: DIAG page on/off | HMD diagnostics page (raw data and the nose diamond) |

Bind at least the HMD on/off command; bind DIAG when you troubleshoot.

IEWS display (category `F-15C DL IEWS`, only with the IEWS display selected in the options):

| Command in the settings | What it does |
| --- | --- |
| F-15C DL IEWS: RWR page | RWR page (as display button 8) |
| F-15C DL IEWS: ADI page | ADI page (as display button 7) |
| F-15C DL IEWS: ENG page | ENG page (as display button 9) |
| F-15C DL IEWS: Next page (RWR / ADI / ENG) | Cycle through the three pages |
The radar cursor on the SIT needs no new binding: it moves with the axis or keys you already use for the radar cursor (TDC).
The package contains no personal diff.lua and no preset key combinations; pick free keys yourself.

## 4. First flight: check the picture position, adjust if needed

The picture's position and tilt come from the PACS display's attachment points (MFD-PLASHKA-*) in the F-15C cockpit model, and it is laid out on the whole PACS glass (130.8 mm wide, 127.9 mm high, top edge tilted back 14.07 degrees). The black background extends another 8 mm on every side, hidden behind the bezel, so no glass shows at the edges when you move your head. The overlay lies in the plane of the glass, so it does not slide against the glass when you move your head with TrackIR or in VR. Normally it fits as installed and needs no alignment.

Check first: start a single-player F-15C mission, look at the lower-left PACS display, and move your head left, right, up and down. The picture should cover the whole PACS display, line up with the edges of the glass and stay put when you move your head.

Adjust only if it does not fit (for example with a replacement cockpit mod, or after a DCS update changed the cockpit model):

1. Press "CAL align mode". The picture turns translucent and shows a cyan frame, yellow corner marks, a cross and MPCD ALIGN; you can see the original PACS display through it.
2. Press "CAL next item" to step through the five items; the current one is boxed in yellow. A tap of an arrow moves one step, holding repeats after 0.4 s and speeds up after 1.5 s, releasing stops at once:

| Item | Arrows | Step |
| --- | --- | --- |
| MOVE | Move the frame left/right/up/down | 0.5 mm |
| SIZE | Left/right = narrower/wider, up/down = taller/shorter. The yellow corner marks move to the new size at once; the picture itself takes the new size the next time you enter the cockpit (the page shows SIZE: RESTART MISSION TO APPLY; in single player, restart the mission from the Esc menu) | 0.5 mm |
| DEPTH | Up = push in, down = pull out (along the screen normal) | 0.5 mm |
| ROT | Rotate the frame left/right | 0.1 deg |
| TILT | Up/down = pitch, left/right = yaw | 0.2 deg |

3. Move your head to check: if the frame slides against the glass, the depth is wrong, so use DEPTH; if the size is wrong, use SIZE. (Do not use depth to fake the size: the picture would then shift whenever you move your head.)
4. Press "CAL save", or press "CAL align mode" again to leave (which saves). SAVED on the page means the file was written.

The alignment is saved in `DCS user folder/Config/F15C_DL_calibration.lua`, a small table of numbers. Delete it to return to the default position; you can also give it to friends who use the same cockpit model. "CAL reset offsets" clears all offsets and restores the default size.
Advanced: to change the base position without editing installed files, create `DCS user folder/Mods/tech/F15C_DL/geometry_user.lua` containing, for example, `return {z=0.745}` (the fields are described in Cockpit/Scripts/Indicator/mpcd_geometry.lua). It takes effect the next time you enter the cockpit.

**PACS text size**: the PACS text is drawn 1.6 times its earlier size, so it reads about as large as the HUD's (the vertical legends on the side rails stop at 1.3 so neighbouring stacks stay apart; the DIAG and CAL pages keep the base size; the ARMT page keeps FC3's own text size whatever this says). To change it, add `pacs_text` (0.8 to 2.0) to the same geometry_user.lua, e.g. `return {pacs_text=1.4}`; it takes effect the next time you enter the cockpit.

## 5. Reading the PACS and IEWS displays

**Buttons and formats**: the 20 buttons around the PACS display can be clicked with the mouse (hovering over one shows PACS 1-20). They are numbered as on the F-15E: 1-5 down the left side, 6-10 left to right along the bottom, 11-15 up the right side, 16-20 right to left along the top. The white legend next to a button says what it does; a box around a legend means "on" or "this format":

| Button | SIT | TSD | ARMT |
| --- | --- | --- | --- |
| 6 / 7 / 8 (bottom) | ARMT / SIT / TSD format | same | 8 TSD (6 and 7 are FC3's MODE and S, inert) |
| 10 (bottom) | - | - | SIT format |
| 1 | THRT threat rings on/off | THRT | - |
| 2 | DCTR / CNTR ownship low / centred | same | - |
| 3 | DIAG page (press again to return) | MAP on/off | - |
| 4 | - | BRT map brightness 1-5 | - |
| 15 / 14 (right, arrows) | range up / down, the range between them | same | - |
| 13, 10 | L16, RDR status (not buttons) | - | - |

Every cockpit starts on SIT, DECENTERED, 80 NM, threat rings on, map on at brightness 2; nothing is saved. While the overlay is switched off (section 3) the buttons do nothing.

**Compass and range** (as the F-15E SIT): in DECENTERED (the default) a large white dashed circle sits around the display centre with ownship below it, and the range is the distance from ownship to the top of that circle; the compass rose (36 places every 10 degrees, N/3/6/E/12/15/S/21/24/W/30/33 written, ticks between) is a small ring around ownship. In CENTERED ownship sits in the centre, the rose is the large ring and the range is its radius; the solid white circle inside is half the range. The rose turns with magnetic heading, the nose always points up and the labels stay upright. The small cyan aircraft is ownship. The range is at the top right; the arrows on the right (PB 15 / 14) change it.

**Lines**:

- Two thin white lines: the left and right limits of the radar azimuth scan, from ownship to the range circle; not drawn with the radar off or in STT.
- Cyan line: from ownship to the primary (locked) target; it stops at the page edge if the target is off the page.
- White lines and circles: the route. The large circle is the current steerpoint, the small circles are the next five, connected in route order.
- White circle with a centre dot: your coalition's bullseye (from the mission file).

**Track symbols** (the number above a symbol is altitude in thousands of feet, e.g. 25 = 25,000 ft; the short line shows heading):

| Symbol | Meaning |
| --- | --- |
| Green circle | Friendly aircraft |
| Red triangle (point along the heading) | Hostile aircraft |
| Yellow square | Unknown |
| Larger cyan circle + number | Member of your flight; the number is the position in the flight (units of the same group sorted by unit number, ownship included; in multiplayer each player spawns separately, so the order may not match the actual numbers) |
| Blue/red trapezoid | Friendly/hostile ship (no altitude shown) |

A solid outline means your own radar also sees the contact (it is in the scan or locked); a dashed outline means only the datalink sees it. An unknown datalink contact is drawn as a flat dashed box.

**Corner readouts** (all bearings magnetic, shown as "bearing-range (NM)"):

- Top right: the range (large, white); below it, in cyan, ownship to the primary target (e.g. `034-034`).
- Below the cyan readout, an amber `+N` means more contacts are on the page than can be drawn (96, nearest first).
- Top centre: amber RDR ONLY = own radar data only; red NO DL = no data. Empty when the full world picture is available; L16 on the right is then boxed. On the TSD the magnetic heading box sits at the top centre.
- Bottom left: A/M/S = AIM-120/AIM-7/AIM-9 remaining, the selected weapon boxed; G = gun rounds.
- Bottom right: green C = chaff, F = flares; cyan readout = bullseye to ownship; amber readout = bullseye to the primary target.
- Top left: the primary target block - identity (HSTL hostile / FRND friendly / UNKN unknown, in the symbol colour), type (up to 10 characters), altitude (thousands of feet), ground speed (kt). With nothing locked it shows the track at the radar cursor, with a white CRSR beside the identity (see "Radar cursor"), and the readouts at the top right and bottom right refer to that track.

**Button legends**: see the table at the start of this section. THRT boxed = threat rings on; DCTR/CNTR shows the current mode; L16 boxed = full world data; RDR boxed = radar on.

**Radar cursor**: with the radar in RWS or TWS, the cursor (TDC) from the radar display (VSD) is drawn on the SIT page too, so you can find datalink contacts on the radar display:

- Two short white bars = where the cursor lies on the SIT. Move it with the axis or keys you normally use for the radar cursor; the bars follow.
- The two numbers to the right of the bars = the altitude coverage of the radar's elevation scan at the cursor range (thousands of feet, upper limit on top, lower limit below), taken from the radar's export data. They should match the two coverage numbers on the radar display.
- Dashed white circle = the contact nearest the cursor (measured by where it appears on the radar display, within about 6 % of the display; the cursor has to move a little further away before another contact is picked, so it does not flicker between two). With nothing locked, the top-left block shows its identity, type, altitude and ground speed, labelled CRSR; the cyan readout at the top right is ownship to that contact and the amber one at the bottom right bullseye to that contact. Ships are not picked.
- How to use it: move the bars onto the datalink contact you are looking for on the SIT, until the dashed circle sits on it. Compare the contact's altitude in the block with the two numbers next to the bars, and use the antenna elevation (scan zone up/down) commands to bring the contact's altitude between the two limits. Once the contact is within radar range and the scan volume, a return shows up at the same place on the radar display, and you can lock it with the TDC.
- Shown only in the BVR main mode (key 2) in RWS/TWS. Not shown after an STT lock, in VS (velocity search: the vertical axis is not range) or in the dogfight modes. In the NAV main mode (key 1) the export data only reports ROUTE and gives no radar sub-mode, so the cursor is not shown there.
- The cursor range can be encoded in two ways (the radar may store the cursor position as "middle = half range" or "bottom = 0"). The mod assumes the first and decides from the altitude coverage the radar reports and from the target range when you lock with the cursor; the result goes to dcs.log (`radar cursor: TDC range convention ...`). If the bars on the SIT and the cursor on the radar display clearly disagree in range, please send the author the dcs.log lines containing `radar cursor` together with Logs/F15DL_radar_trace.tsv.

**The DIAG page** shows the export state, the number of threats and steerpoints, the age in seconds of each data section (TRK tracks, STS status, RDR radar, THR threats, ARM stores, POS ownship position) and the current alignment offsets. It is for troubleshooting. PB 3 on the SIT opens it; press it again to return.

**The TSD page**: every SIT symbol over the theatre's charts, nose up.

- The charts are DCS's own Raster Charts (the 1:1,000,000 aeronautical charts the mission editor shows), read from your own game folder, Mods/terrains/<theatre>/RasterCharts, when the cockpit loads. The mod ships and copies no map files: nothing to download, no disk space used.
- The large white circle is the range ring, its radius the range shown on the right; the dashed circle is half the range. DCTR/CNTR moves ownship only; the scale stays. The white triangle with N on the ring points to map north (magnetic north while the position data is missing); the box at the top is the magnetic heading.
- MAP boxed = map on; the number under BRT is the map brightness: 1 darkest, 5 the charts' own colours, default 2 so that the symbols stand out on the pale charts.
- NO CHARTS in the middle: no charts were found for this theatre (or the map is off in the options); NO POSITION: the server does not allow ownship export, so the map cannot be placed (the symbols still work).
- The map takes about 330 MB of video memory (all chart tiles of a theatre). Turn it off in the options if you do not need it (see "Options" below).
- If the map shows white, black or blocky squares, please send the author the dcs.log lines containing `TSD map` and `terrain marker` (section 9).

**The ARMT page** (after FC3's own PACS stores page, Figure 23 of the F-15C flight manual): white text and a planform in cyan dots. Under the L, C and R buttons at the top: the left wing, centre-line and right wing pylons, FUEL with a tank on, PYLON without. Top left: the gun rounds (counted down in tens, as the manual says) followed by B3 DGR FWD, then HIGH B2 MAN and B1 AUT (FC3's fixed legends); a dotted box round the rounds while the gun is selected. Top right: CHF / FLR chaff and flares, CMD MSS, GLOBAL. The eight missile stations: the forward fuselage pair at the top, the four wing rails across the middle (outboard ones outside), the aft fuselage pair at the bottom; each with a status line over the missile (9M / 9X / 9L / 9P AIM-9, 7M / 7F / 7MH / 7P AIM-7, 120B / 120C AIM-120). Status: RDY (both lines in a dotted box) = the selected station; STBY = same class as the selected missile (AIM-7 and AIM-120 both count as MRM); SRM / MRM = the other class. NML, A/G, SCAN on the left, COOL (boxed while an AIM-9 is aboard) and MENU on the right, MODE, S and SIT along the bottom are FC3's button legends, level with this cockpit's buttons; only SIT (PB 10) works, and the unlabelled PB 8 still opens TSD. The "stores by export index" line in dcs.log lists what each station carries. The data comes from the ownship export; without it the page shows NO STORES DATA.

**IEWS display (RWR / ADI / ENG)**: with the IEWS display selected in the options (the default), the upper-right TEWS is replaced by the display of the F-15J IEWS cockpit mod (by Misuta-T, used with permission). Its buttons can be clicked: button 8 (bottom centre) RWR, button 7 (the next one to the right) ADI, button 9 (the next one to the left) ENG; the page shown is boxed. Key bindings are in section 3.

- **RWR page** (as the F-15E TEWS page): a white compass rose (every 10 degrees, numbers at every 30) turning with magnetic heading, nose up, ownship in the centre, white triangles on the four edges. The symbols are DCS's own RWR codes (such as 29, 11, 10; U = not recognised): white = search, yellow = lock / track, flashing red = missile guidance (LAUNCH flashes at the top left as well, under the ECM status); a hat above a symbol = airborne emitter; a white diamond = the highest-priority threat. The distance from the centre shows the threat level (guidance, then lock, then search, stronger signals further in), not range; symbols on the same bearing are spread a little. Chaff and flare counts at the top right. Top left: the ECM (jammer) status: green ECM ON = on, white ECM OFF = off, amber ECM FAIL = failure lamp lit; from FC3's sighting-system export (ECM_on) and its failure lamp, so like the RWR it needs sensor export, and nothing shows without it. The RWR picture needs the server to allow sensor export (always in single player); without it the page shows NO DATA.
- **ADI page** (as the F-15E ADI page): heading tape at the top (a tick every 2 degrees, numbers every 10, the green caret marks the heading), with a white arrow at the bearing of the current steerpoint and its magnetic bearing below. Left box: indicated airspeed (knots), angle of attack after the alpha symbol below it; right box: barometric altitude (feet), vertical velocity (feet per minute) after VV. In the middle the attitude ball: lavender stripes for the sky, sand stripes for the ground, "1-0" style pitch labels every 10 degrees and a bar every 5; the W aircraft symbol fixed in the centre, horizon reference marks either side of the ball; the bank scale below the ball (10, 20, 30, 45, 60 degrees) with a white pointer turning with the bank. At the bottom the turn needle (green triangle; the inner ticks are standard rate, 3 degrees a second) and the slip ball. INS on the left and RCD and M on the right are drawn as on the F-15E page; the F-15C has nothing behind them. Attitude, airspeed and AOA come from the cockpit itself, the steerpoint bearing from the ownship export.
- **AOA units**: the HMD and the ADI page show angle of attack in the cockpit units of the HUD and the AOA gauge (DCS F-15C: units = degrees + 10), so they read the same as the HUD.
- **ENG page** (as the F-15E ENGINE page): for each engine RPM%, turbine temperature TEMP C, fuel flow FF/PPH (pounds per hour), nozzle position NOZ POS% and oil pressure OIL PSI. Below, CRUISE DATA: RANGE NM and TIME HRS MIN are the distance and time on the fuel above END FUEL (1200 lb) at the present fuel flow and ground speed. RPM, temperature, flow and fuel come from the ownship export; nozzle and oil pressure are not in the export, so they are read from the needles of the cockpit gauges (if this DCS does not allow that, the two rows show --). COMMAND ALT KFT, COMMAND MACH, 800 ENM B, ATDP TEST, RCD and M are drawn as on the F-15E page with fixed values; the F-15C has no data for them.
- **Do not run it together with the original F-15J IEWS mod**: both draw a display in the same place. If you have the original installed, set its type to None under Options > MODS > F-15J IEWS, or move it out of Mods/tech.

**VSD (upper left, radar display)**: the look follows the Falcon BMS F-15C VSD: a dark grey housing with the BIT legend and button at the upper right. The housing texture is drawn for this plugin; no BMS file is used. Radar display in the options has three choices:

- **FC3 radar + datalink layer (default)**: the housing has a window, and in it is FC3's own radar picture: radar targets, the launch-zone triangle and Rtr box, missile times and target speed, heading and altitude are all drawn by FC3 and agree with the HUD. The datalink targets are a separate transparent layer on top. It lies on the plane FC3 draws its VSD on (position taken from the RADAR-PLASHKA connectors of the FC3 cockpit model) and uses FC3's own B-scope coordinates (range and azimuth scale from the radar export), so a datalink symbol sits around FC3's radar target.
  - Symbols (F-15E colours): friendly green circle, hostile red triangle, unknown yellow square; dashed until locked, solid when locked, a star for the primary target with its aircraft type below; the number above is the altitude (thousands of feet), the short line the heading. Nothing is drawn outside the B-scope box.
  - Without sensor export the plugin does not know FC3's range scale, so the datalink layer hides itself; the housing and FC3's picture stay.
  - Alignment: if the datalink symbols do not sit on FC3's radar targets in the game (with another cockpit mod, say), add `vsd_dl_frame = true` to `Saved Games\DCS\Mods\tech\F15C_DL\geometry_user.lua`: a thin magenta box and cross show where the plugin puts FC3's grid. Then adjust with `vsd_dl_x`, `vsd_dl_y` (metres, added, right / up positive) and `vsd_dl_scale` (factor), e.g. `return {vsd_dl_frame=true, vsd_dl_y=0.001}`.
- **Plugin VSD (own radar picture)**: a square screen covers FC3's display and the plugin draws the F-15C VSD of the manual pictures itself (below). Its launch zone and missile times come from the exported data and may differ from FC3's own.
- **Stock VSD**: FC3's radar display as it is.

With Plugin VSD the screen shows:

- **B-scope (azimuth-range)**: azimuth across (60 degrees each side, lines at +-30), range up (0 at the bottom edge, the range scale at the top), a four-by-four grid.
- **Window 1 (top row)**: the locked target's true airspeed, aspect angle (in tens, L/R = the side of the target you are on) and magnetic heading; after a launch the missile times (time to active / H time to impact); the radar range at the top right.
- **Window 2**: the > on the right edge marks the target range, the number left of it is the closure (knots).
- **Window 3 (bottom row)**: G ground speed, magnetic bearing-range to the current steerpoint, time of flight before a launch (SEC), T true airspeed.
- **Window 4**: target altitude after the < on the left, e.g. 28-0 = 28,000 ft.
- **BIT window (lower left)**: bar and mode / PRF, e.g. 4TWSH, 1HIGH, 1 MED.
- **Left edge**: antenna elevation caret <; the two small circles are the top and bottom of the elevation scan with the altitudes they cover (thousands of feet, when the radar reports them). Bottom edge: the two small circles are the azimuth scan limits, the V is the antenna azimuth. The || in the middle is the acquisition cursor (RWS / TWS); the line across is the horizon (moves with pitch and bank).
- **Launch zone on the right edge**: short line at the top RAERO, thick short line RPI, a box from RTR down to the bottom edge, short line RMIN. With an AIM-7 / AIM-120 selected and a lock, the ASE circle and steering dot are in the middle (the circle grows from RAERO in to RTR).
- **Steerpoint**: a small triangle with its number at its bearing and range (held at the edge when beyond the display).
- **Own radar targets** (VSD green): small filled square = search target; with a short heading line = TWS track; box with a medium heading line = secondary designated target; box with a triangle above and a long heading line = primary target, with its type below.
- **Datalink targets**: symbols as above; a datalink target your own radar also sees has a small green square inside the dashed symbol.
- **When it shows** (Plugin VSD): only while the server allows sensor export. Without it (the servers where the RWR page shows NO DATA) the plugin's VSD hides itself and FC3's own VSD shows as usual. Always in single player.
- **Differences from FC3's own VSD**: FC3 does not export the antenna's actual position or the current bar, so the V on the bottom edge and the bar number in the BIT window follow a simulated sweep over the exported scan zone (70 degrees a second), and the bar count is estimated from the elevation scan (one bar per 2.5 degrees). ROPT, loft angle, target identification (WAIT) and jamming targets in the manual pictures have no data in FC3 and are not shown. The B-scope also stays in the VS, BORE and other dogfight modes.
- **Position**: worked out from the FC3 cockpit model; normally nothing to adjust. If FC3's own VSD shows at an edge in the game, add `vsd_x`, `vsd_y`, `vsd_z` (metres, added) or `vsd_pitch` (degrees, added) to `Saved Games\DCS\Mods\tech\F15C_DL\geometry_user.lua`, e.g. `return {vsd_y=0.002}`.

**Options**: Options > MODS > F-15C DL:

| Option | Values |
| --- | --- |
| Right display | IEWS display: RWR / ADI / ENG (default); Stock TEWS = the original TEWS, without the IEWS model and device |
| TSD map (raster charts) | On (default); Off = no charts read, saves video memory, the TSD shows the symbols only |
| Radar display (VSD) | FC3 radar + datalink layer (default) = housing + FC3's picture + datalink layer; Plugin VSD (own radar picture) = drawn by the plugin; Stock VSD = nothing added |
| HUD filter | On (default) = a dark half-transparent sheet in front of the two HUD glasses; Off = none |

Changes apply the next time a cockpit loads.

**HUD filter**: a dark half-transparent sheet (colour 28, 38, 48 at 50 % opacity) 2 mm in front of the HUD's two combiner glasses, so the sky behind the HUD is darker and the HUD symbols stand out. It is part of the plugin's own panel model (Shapes/F15C_DL_*_HUDF.edm), shaped after the FC3 cockpit's HUD glass and laid once where the two glasses overlap; no game file is changed. For a lighter or darker filter, change the alpha of Mods/tech/F15C_DL/Textures/F15DL_HUD_Filter.png (higher = darker) and restart DCS. With another cockpit model (a cockpit replacement mod) the HUD glass may sit elsewhere, or that cockpit may bring its own filter: turn this option off.

## 6. SAM threat rings

**Where the data comes from**: like the L16 tracks, from the world object list of the standard DCS Export API (LoGetWorldObjects). The mod groups the hostile coalition's ground air-defence units and ships by group, centres each ring on the mean position of the launchers and draws it with the nominal maximum range of that system. Only hostile sites are drawn, not friendly or neutral ones. When the server turns object export off (common in multiplayer) there are no threat rings - only RDR ONLY, as with the L16 tracks.
The site list is refreshed with each world read (every 1-20 s, see section 8): a new site appears at most one read interval late, and a destroyed site disappears at the next read. The ring positions relative to ownship are recomputed every 0.1 s, independent of the read interval.

**Colours**:

| Colour | Meaning |
| --- | --- |
| Amber | Radar emitting, or state unknown |
| Magenta | Ownship is inside the ring (within range) |
| Grey | Radar off, or the site's search/tracking radar no longer exists (e.g. only launchers left); grey wins over magenta |

The radar state comes from the RadarActive flag of the units in the export data: the 16 sites nearest ownship are re-checked every 2 s (a destroyed radar vehicle is noticed then too), the others with each world read.

**Label in the centre of a ring**: a number is the SA number (2, 3, 5, 6, 8, 9, 10, 11, 13, 15, 19); S = early-warning radar (letter only, no ring); PT = Patriot, HK = Hawk, NS = NASAMS, RO = Roland, RP = Rapier, H7 = HQ-7, CH = Chaparral, AV = Avenger, LB = Linebacker; ships: N4/N6/N9/N12 = SA-N-4/6/9/12, H9/H16 = HHQ-9/16, SM1/SM2 = Standard SM-1/SM-2. AAA (A) and MANPADS (18 = Igla, ST = Stinger) are off by default to keep the picture clean.

**How many and how far**: every 2 s the export side sorts the sites by distance to the edge of their ring and hands the nearest (most dangerous) 60 to the page; the page draws at most 12 rings at a time, again nearest ring edge first. A ring whose centre is off the page but which reaches onto it is drawn on the page as far as it shows. Ring size scales with the range. Large rings are made of 64 short dashes and look dashed; smaller rings on the page use fewer dashes (32/16/8, the same dash length) and look solid, which saves many draw calls.

**The ranges are nominal**: they come from public sources, not from DCS internals, and do not mean the site can hit you right now. To change a range, add a system or turn on AAA/MANPADS, create `DCS user folder/Mods/tech/F15C_DL/threat_user.lua`, for example:

```lua
return {
    options = {aaa = true, manpad = true},
    systems = {
        -- code: label code (1-99 shown as a number); range: metres; p: {a lowercase part of the unit type name, role}
        {code = 10, range = 90000, kind = 'sam', p = {{'s-300ps 5p85', 'ln'}, {'s-300ps 40b6m', 'tr'}}},
    },
}
```

Your table is matched before the built-in one. Roles: ln = launcher without its own radar, telar = launcher with radar, ir = infrared/optical launcher, tr = separate radar, ewr = early-warning radar, ship = ship. The built-in table is in export/threat_table.lua. Changes take effect when you re-enter the mission.

## 7. Helmet display (HMD)

The layout follows the A/A page of the Modern F-15E (WDL) HMD: own radar and datalink contacts, a TD box and locator arrow for the current target, flight data, the missile range scale and missile times are drawn on the helmet, so you see them wherever you look. It only displays; the aircraft and its weapons are unchanged.

**On/off**: on every time you enter the cockpit, with a cross in the middle of the view; toggle it with "F-15C DL HMD: On / off". The HMD and the SIT page share one export channel: without the export running you get the cross and the data blocks but no contact symbols. Nothing is shown in external views.

**Size and colour**: every symbol, character and data block is drawn 1.5 times larger by default, with 2.4 mrad lines and bold characters; contact symbols still sit on the targets' real directions, only the symbols themselves are larger. The colour is the FC3 HUD's: like the HUD, green light added to the view (pure green at luminosity 115), so the HUD and the HMD look alike where both show target data. Like the HUD, it fades against a very bright background (white cloud, the sun). All of it can be changed in hmd_user.lua (see "Alignment trim" at the end of this section):

| Field | Default | What it does |
| --- | --- | --- |
| scale | 1.5 | Overall size factor (0.6-2.5) |
| stroke | 2.4 | Line width, mrad (before scale) |
| color_r / color_g / color_b | 0 / 255 / 0 | Colour (0-255); the default is the HUD's pure green |
| blend | 1 | 1 = light added to the view (default, as the HUD); 0 = colour drawn over the view (in DCS this shows at half brightness and opaque, a dark green; not recommended) |
| brightness | 115 | Luminosity of lines and symbols (40-600; 255 = the colour at full, higher = brighter) |
| text_brightness | 115 | Luminosity of characters |
| opacity | 255 | With blend = 0 only: opacity |
| outline | 0 | Width of an edge round lines and characters, mrad (0-3; 0 = none, the default) |
| outline_alpha | 170 | Opacity of the edge (0-255) |
| edge_r / edge_g / edge_b | 0 / 25 / 10 | Colour of the edge. E.g. `return {outline = 1.3, outline_alpha = 70, edge_r = 60, edge_g = 255, edge_b = 60}` gives a faint green glow |
| bold | 0.07 | Bold characters: each drawn twice, this fraction of its height apart (0-0.2; 0 = once) |
| after_posteffects | 1 | 1 = drawn after the post effects (as ED's A-10C II helmet) and after the plugin's other displays, so the VSD and the PACS cannot cover it; 0 = drawn in the general pass (the VSD frame and the PACS page draw over it) |

**Data blocks** (green, single colour, in the HUD's style; they move with your head):

- Line-of-sight centre: with an AIM-120 selected, the ASE circle (dashed without a lock, solid with one); otherwise a small cross.
- Top-left box: indicated airspeed (knots), with angle of attack after the alpha symbol (∝) below it, in the cockpit units of the HUD (degrees + 10). Top-right box: barometric altitude (feet), thousands large and the last three digits small, e.g. 25000 as a large 25 and a small 000; below 1,000 ft a single number.
- Top box: aircraft magnetic heading; bottom box: magnetic heading of your line of sight.
- Three lines at the lower left: the selected missile and how many are left (A = AIM-120, M = AIM-7, S = AIM-9, followed by the variant letter, e.g. A4C = four AIM-120C) with the radar mode (RWS/TWS/STT/VS/BORE/VERT/SS); Mach number; current G and the highest G of the sortie (e.g. 1.3 5.2G).
- Three lines at the lower right (with a locked target): R = target range (NM); the time line (see "Missile times" below); bearing-range from the bullseye to ownship (e.g. 064-46, the same as the cyan readout at the bottom right of the SIT).
- The range scale is to the right of the line-of-sight centre, see "Missile range scale" below.
- While you look through the HUD (line of sight within the HUD), these data blocks, the ASE circle, the range scale and the small centre cross blank out so they do not overlap the HUD.
- While you look down at the instruments and displays (within 90 degrees left or right of the nose and below about 15 degrees, lower the further to the side), the whole HMD including the cross blanks out, so it does not cover the SIT page on the PACS.

**Contact symbols** (fixed on the contacts' real directions; only those within about 15 degrees of your line of sight are shown):

| Symbol | Meaning |
| --- | --- |
| Triangle, point down | Hostile aircraft |
| Circle | Friendly aircraft |
| Flat rectangle | Unknown |
| Circle with a number above it | Member of your flight; the number is its position in the flight |
| Box (TD box) with a number to its right | The current target (the same one as the HUD's TD box); the number is slant range (NM); an X in the box means it is friendly; a star below the box is the shoot cue (the fire control says you can launch) |
| Number below a symbol | Seconds until our missile is estimated to hit (an estimate, see "Missile times"); a leading A means the AIM-120 has gone active; "--" means a missile is in flight but no intercept can be estimated (fired out of range, or the target turned away) |
| Arrow from the cross, number below the cross | The current target is outside the field of view: the arrow points where to turn your head, the number is how far the target is off your line of sight (degrees) |

Solid means your own radar sees it too, dashed means only the datalink sees it (as on the SIT page). Range (NM) is to the left of a symbol, altitude (thousands of feet) to the right. At most 32 symbols are drawn, nearest first. While the current target is inside the HUD, the HUD's own TD box shows it and the HMD does not draw a second one (except with the DIAG page on).

**Missile range scale**: with a locked target, and once FC3 has computed a launch zone for the selected missile (that is, when the HUD shows its range scale), a vertical scale appears to the right of the line-of-sight centre, with the same scale and numbers as the HUD's range scale. The bottom is zero range; the top (the number on top, in NM) is the radar's current range setting, as on the HUD, and with an AIM-9 selected a fixed 10 NM, also as on the HUD. The value at half scale is marked on the right at the middle. Marks beyond the top of the scale are not drawn; a target beyond it keeps the caret at the top.

| Mark | Meaning |
| --- | --- |
| Medium tick on the right | Rpi: maximum range against a non-manoeuvring target holding its speed, with the current steering (the HUD's Rpi bar) |
| Solid bar on the right, its top | Rtr: maximum range against a target that turns and runs (the HUD's Rtr bar); the bar runs from minimum range up to Rtr, where the target cannot escape even by turning away |
| Shortest tick on the right | Rmin: minimum range (the HUD's Rmin bar) |
| Longest tick on the right, with its end bent down | Raero: the farthest the missile can fly aerodynamically. FC3 hands this number out but the HUD does not draw it; the HMD shows it for reference |
| Caret ">" on the left and the number beside it | Current target range from the radar (stays at the top when beyond the scale); the number is the radar's closure rate (knots) |
| SHOOT below the scale | The fire control says you can launch (the same source as the HUD's shoot cue); with the TD box in view, a star below the box instead |

None of these values is estimated by the mod: the marks are the launch zone FC3 has computed for the selected missile and the locked target, target range and closure come from the radar's lock data, and the top of the scale is the radar's range setting - all the same sources as the HUD's range scale, changing in real time with altitude, speed, target aspect and closure. For a scale chosen from the maximum range instead (5/10/20/40/80/160 NM, keeping Raero on the scale), write `dlz_scale_mode = 0` in hmd_user.lua.

The range scale is hidden: without a locked target; when FC3 gives no launch zone (with no missile selected the HUD has no range scale either); while you look through the HUD (the HUD has its own range scale, and the HMD data blocks always blank there); while you look down into the cockpit; and when the data has stopped for more than 1 s. You can move it in hmd_user.lua with dlz_x, dlz_y and dlz_height (milliradians).

**TWS volleys**: in FC3's TWS the first designated target is the primary, and targets designated after it queue up in order; after each AIM-120 launch the HUD steps to the next designated target, and back to the first after the last. The export API keeps the target list in the same order and does not say which target the HUD is on, so the mod steps at each launch as well: the range scale, the TD box, range and time at the lower right, and the SIT primary target block and lock line all follow the HUD. If you see the HMD and the HUD on different targets, please send the author your dcs.log (each launch logs a `launch: ...` line, see section 9).

**Missile times (estimates)**:

- Before launch: the time line at the lower right shows "nn SEC" (steady), the estimated time of flight if you fired at the current target now; nothing is shown when the target is out of range (no intercept estimated).
- After launch: under the symbol (or TD box) of every target that one of our missiles is flying at, the estimated seconds to impact, counting down to 0; with an A in front once the AIM-120 is estimated to have gone active (about 10 NM from the target); with several missiles at one target, the earliest. While a missile of ours is flying at the current target, the time line at the lower right shows a flashing "nn SEC", followed by "T nn", the seconds until the AIM-120 goes active.
- A missile is dropped when its target is shot down (leaves the world list), 2 s after its estimated impact, or after its longest flight time.
- High and fast, a long shot can take the missile more than two minutes to reach FC3's maximum range. As long as the target is inside Raero the estimate gives a time (up to 240 s), instead of a blank or "--" for a long flight.

These times do not come from FC3: the DCS Export API cannot see missiles in flight, so the mod estimates them from the launch time, the target's live motion and the missile's performance - the missile is modelled as a boost phase followed by drag deceleration toward the predicted intercept point, with the drag of each shot calibrated to the maximum range RAERO that FC3 gives for it. The trend with range therefore matches the launch zone, but the exact seconds will differ from FC3's own M (impact) / T (active) timers on the HUD, and they jump when the target manoeuvres. For every missile, dcs.log gets one line with the estimate at launch and one with what actually happened, e.g. `missile 2 (AIM-120 at 18801153): target left the world list (destroyed?) 38.2 s after launch; estimate at launch 41.0 s`. The moment the target is shot down is the actual time of impact, so sending these lines to the author helps calibrate the estimate.

**Range and declutter**:

- Range cycle: 10/20/40/80 NM, 80 by default. The locked target, TWS tracks and flight members are shown at any range.
- Declutter: 0 = everything; 1 = hide contacts seen only by the datalink (flight members excepted); 2 = no contact symbols, only the TD box, the arrow and the data blocks.
- After each key press the current setting shows near the bottom for about 2 s.

The data sources are the same as for the SIT page (section 8).

**DIAG page** (DIAG page on/off): raw data at the top left, plus a diamond showing where the aircraft's nose points. With your head straight, the diamond should sit on the central cross and match the HUD's nose marker. With the DIAG page on, a current target inside the HUD gets a TD box too, so you can compare it directly with the HUD's own TD box. The rows:

| Row | Meaning |
| --- | --- |
| POSE / AGE / HZ | Head pose data: 1 = normal, 0 = no data, 2 = interrupted, 3 = not in the cockpit view; delay (ms); records received per second (should be close to the frame rate) |
| HEAD | Line of sight relative to the nose: yaw, pitch (degrees, right/up positive) |
| SVC | Head angles DCS sends to cockpit devices directly: 1 = received; then yaw and pitch |
| SIGN / SRC | Bank sign (detected automatically, normally 1); data source: 1 = world, 0 = own radar, 2 = none |
| ROWS / VIS | Contacts received; contacts drawn in the field of view |
| READ / W / MISS | How the cockpit reads the pose: 1 = following a kept-open file, 2 = reopening each time; how the export writes it: 3 = continuous stream, 2 = reopening each time; missed reads while following (after 3 it switches to reopening) |
| DLZ | Raw launch zone (NM): Raero, Rpi, Rtr, Rmin; -1 without data |
| SCALE / SRC | Top of the range scale (NM); source: 1 = the radar's range setting (as the HUD), 2 = AIM-9 fixed 10 NM, 0 = automatic |

**Alignment trim** (rarely needed): if all contact symbols sit off the real targets by the same amount, create `DCS user folder/Mods/tech/F15C_DL/hmd_user.lua`:

```lua
return {bias_x = 0, bias_y = -3}   -- milliradians, positive = right/up; 1 degree is about 17.5
```

The same file takes the size and colour (see the table at the start of this section), e.g. `return {scale = 1.5, brightness = 450}`, and also contact_fov (radius of the field in which contacts are shown, degrees, 15 by default), cockpit_blank (0 = do not blank while looking down into the cockpit), dlz_scale_mode and more; the fields are listed in Cockpit/Scripts/hmd_config.lua. The file is read as data only - code in it is not run - and values outside their range are limited to it. Changes take effect the next time you enter the cockpit, and the file is kept when you uninstall.

**Not possible**:

- Radar acquisition along the line of sight (the Modern F-15E HMD's BST / super search slaved to the helmet) and off-boresight AIM-9 cueing with the helmet: FC3's radar and seeker logic lives in the game executable and is not open to Lua.
- Head roll is applied to the contact symbols only; the data blocks are not corrected for roll.
- No cockpit masking: a target behind the airframe still shows its symbol, as on the real JHMCS.

## 8. Data sources, performance and multiplayer

**Data sources**: L16 means the server allows object export, so all aircraft in the world are used and coloured by coalition. This is a simulated datalink picture and does not reproduce the detection and identification logic of the real F-15C FDL / Link 16. RDR ONLY means only contacts your own radar sees: identity is always unknown and there are no threat rings. A server can restrict the export of objects, radar data or ownship data, and the mod does not get around those restrictions; multiplayer servers usually turn object export off, which leaves RDR ONLY.

**No API changes, no red shield from this mod**: the mod uses only the standard Export.lua functions. It does not call net.dostring_in, needs no unsafe API setting in autoexec.cfg and does not modify MissionScripting.lua; apart from the shared Quaggles input script it puts no file into the game installation folder. The bullseye readouts use F15DL_bullseye.lua, a read-only hook in the DCS user folder: once per mission, 15 s after the start (to stay clear of the sync phase when joining a multiplayer server), it reads the mission's bullseye coordinates and writes them to a small file in Logs.

**Amount of data and refresh rates**:

- The export side sends at most the 160 aircraft and ships nearest ownship (the locked target is always among them); the SIT page draws only those within the displayed range, the nearest 96 first, with +N at the top right for the rest.
- The world object list (LoGetWorldObjects) is read every 1-20 s. The interval adapts to how long the last read took (about 250 times the read time, at least 3 s with more than 1,500 units), and the list is processed over the following frames, at most 1,000 units per frame.
- Between reads, the nearest contacts are refreshed one by one with LoGetObjectById: the nearest 40 every 0.2 s, the next 80 about once a second, the rest only at world reads; contacts newly seen by your own radar are added at once. A newly spawned aircraft appears at most one read interval (1-20 s) late.
- Every 2 s the SAM sites are re-sorted by distance to their ring edge, and the radars of the nearest 16 are re-checked.
- The export side writes one data file, `Logs/F15DL_data_v2.txt`, every 0.1 s; the cockpit side skips unchanged data and writes display parameters only when a value changes.
- HMD head pose: the export side writes one record of about 170 bytes per frame, alternating between `Logs/F15DL_pose_v2a.txt` and `F15DL_pose_v2b.txt` (both only a few kB); the HMD cockpit device reads every 0.01 s.

**Measuring in DCS**: while flying the F-15C, dcs.log gets perf lines every 60 s, for example:

```
F15DL ... perf: export 11.72 ms per second (534 cycles, max 19.9 ms); world 4092 objects, 17 scans, scan avg 7.4 ms max 19.0 ms, every 3.0 s, sort 104.3 ms
F15DL ... perf: cockpit 6.18 ms per second (avg 0.309 ms per update, max 2.2 ms), 99 parameter writes per second
```

- `export ... ms per second`: milliseconds of the main thread the export side uses per second (typically about 10-25); `max` is the longest single run, usually the frame with a world read.
- `world N objects`: units in the world; `scan avg/max`: time of one world read; `every`: the current read interval.
- `cockpit ... ms per second`: milliseconds per second used on the cockpit side; `parameter writes`: display parameters written per second.
- The HMD adds two lines: on the export side `HMD pose: N records in 60 s (...), X ms per second` (the cost of writing the head pose; about 40-50 ms per second in DCS 2.9.31), and on the cockpit side `HMD: perf: ...`.

**Optional settings**: if scan max is large (say above 50 ms) and you notice a hitch every few seconds, create `DCS user folder/Mods/tech/F15C_DL/export_user.lua`:

```lua
return {
    scan_min = 10,      -- minimum seconds between two world reads (1-60); without it the interval follows the measured cost
    -- world = false,   -- remove the leading -- to skip world reads entirely: no L16 tracks or threat rings, own radar only (RDR ONLY), as on a server with object export off
}
```

It takes effect when you re-enter the mission; the `export hook installed` line in dcs.log shows the setting in use. With a longer interval, new aircraft and sites also show up correspondingly later (aircraft seen by your own radar are not affected). A broken file is ignored and the defaults are used; uninstalling does not delete it.

**Other mods**: each of the two mods only works in its own aircraft; while you fly the F-15C, the MiG-29S SA export script just checks the aircraft type each frame and returns. The cost of SRS, Tacview and other export scripts is not included in the perf numbers above, and disconnects caused by the network or the server itself cannot be fixed by this mod.

**Other limits**:

- The overlay is drawn after post-processing, so it covers your arms, the stick and the like; use the overlay toggle when you need the original PACS.
- A different cockpit model (a cockpit replacement mod) can put the screen elsewhere; align it as in section 4. The IEWS display model is part of this mod; the F-15J IEWS mod is not needed (running both conflicts, see section 5).
- The package contains no extra permission settings, custom fonts or DLLs, and no files of other aircraft; the IEWS display model and textures come from the F-15J IEWS mod (used with permission).

## 9. Troubleshooting

If you get "Install.ps1 does not exist", or the path contains AppData/Local/Temp and a zip temporary folder, the package was not fully extracted: close the window, extract the whole ZIP and run it again from a normal folder.

**First checks** (worth going through once on your first flight):

1. Start a single-player F-15C mission, check that the overlay toggle switches between the SIT page and the original PACS, then check the picture position as in section 4.
2. Lock a target and check the cyan line, the top-left bearing/range and the type at the bottom right; drop countermeasures and watch C/F count down; fire a missile and watch A/M/S count down.
3. Place a hostile SA-6 or SA-11 site and check the ring's position and colour; it should turn magenta when you fly into it, and disappear and come back when you press THRT.
4. HMD: symbols stay on the targets as you turn your head, the TD box sits on the locked target, and an arrow appears when it is out of view; after a pause, or when you come back from an external view, the symbols should return within about 0.3 s. If all symbols sit off the targets, note the direction and roughly how far, and correct it with the bias in hmd_user.lua (section 7), or report it to the author.
5. Range scale: with a target locked and a missile selected, the HMD scale should match the HUD's range scale: the same top of the scale, and the Rpi, Rtr and Rmin marks and the target range at the same places (open the HMD DIAG page to compare the raw values in the DLZ and SCALE rows).
6. TWS volley: check that the HMD's TD box and range scale step to the next target together with the HUD. Missile times: before a launch, note FC3's M time under the VSD and compare it with SEC at the lower right of the HMD.

**Common problems**:

- **No F-15C DL categories in the controls**: make sure the F-15C is selected and that Quaggles is in the game installation folder's Scripts/Hooks (dcs.log should contain `Quaggles.InputCommandInjector ... Successfully injected function wrapper`). Then compare, using the table in section 2, the actual path of the F-15C input files in your game with the paths under InputCommands - no extra and no missing folder level. If they still do not match, set verboseLogging to true in InputCommands/settings.lua, restart DCS and search dcs.log for `Translated path`: that is the path Quaggles actually looks for.
- **The page shows but has no data** (NO DL, EXPORT 0 on the DIAG page, or AGE counting up): check the F15DL block at the end of DCS user folder/Scripts/Export.lua, and check in a mission that Logs/F15DL_data_v2.txt is being updated. If another export script earlier in Export.lua fails, dcs.log shows `an earlier Export.lua hook failed`, and this mod carries on regardless.
- **No bullseye symbol or readouts**: make sure F15DL_bullseye.lua is in DCS user folder/Scripts/Hooks; dcs.log should contain `bullseye hook loaded` and, about 15 s after the mission starts, `bullseye written`, and Logs should contain F15DL_bullseye_v1.txt. Nothing is shown if the mission sets no bullseye for your coalition.
- **No picture at all**: search dcs.log for F15DL. You should see `F-15C DL export hook installed v2.0.0`, `device initialized v2.0.0` and `MPCD overlay v2.0.0 built`, for the HMD `HMD page v2.0.0 built` (followed by the size factor and the colour) and `HMD: device initialized v2.0.0`, for the IEWS display `IEWS display v2.0.0 built` and `IEWS display device initialized`, and for the VSD `VSD v2.0.0 built`. If a line is missing, check that the matching files are in the right place.
- **No map on the TSD**: the dcs.log lines containing `TSD map` give the reason (`off in the options`, `no chart index found (tried: ...)`, or `N tiles of the 64 m/pixel set from ...`); when a mission starts loading there should be `terrain marker: <theatre>, game folder ...` (from F15DL_bullseye.lua). With `N tiles` but white, black or blocky squares, the cockpit cannot load the chart textures: please send the author these lines and any texture errors from dcs.log.
- **Buttons do not react**: hovering over a button should show PACS 1-20 or IEWS 1-20. If not, check that the two EDM files are in Mods/tech/F15C_DL/Shapes. Other mods that add clickable buttons to the F-15C (such as Clickable FC3) may compete for the same spot; please report it to the author.
- **Upper-right display wrong**: check which Right display is selected in the options, and whether the original F-15J IEWS mod is still enabled (section 5). NO DATA on the RWR page: the server does not allow sensor export (never in single player).
- **The HMD shows the cross and data blocks but no contact symbols**: look at the `HMD pose` and `HMD: perf` lines in dcs.log (poses per second, state, read mode) and send them to the author.
- **Stutters or disconnects on a multiplayer server**: check the perf lines in dcs.log first (section 8). If export uses far more than a few tens of ms per second, or scan max is large, raise the read interval or turn world reads off with export_user.lua. If the numbers look normal and it still stutters, the cause is most likely another mod, the network or the server; uninstall this mod once to compare.
- **Wrong scan-limit direction, radar mode, or radar cursor position on the SIT**: Logs/F15DL_radar_trace.tsv (one line per cursor move, at most 600 per flight) and Logs/F15DL_modes_seen.txt record the raw values, and the dcs.log lines containing `radar cursor` record the cursor range decision. Please include them when you report to the author.

**HMD and range scale log lines** (lines starting with F15DL in dcs.log):

| Log line | Meaning |
| --- | --- |
| `HMD pose: file handle methods: write ..., flush ..., setvbuf ..., seek ...` | Logged at the first head-pose write: which operations DCS's Lua file handles support |
| `HMD pose: writing a record stream through one handle kept open ...` | Writing continuously through one kept-open file, the cheapest way |
| `HMD pose: record stream not usable (...); writing each record by reopening the file` | The kept-open file cannot be used, so each record is written by reopening the file; this is the usual case in DCS 2.9.31 and does not affect the display |
| `HMD: first view pose record received (export writer mode N)` | The cockpit side received its first pose record; 3 = continuous stream, 2 = reopening each time |
| `HMD pose: N records in 60 s (...), X ms per second` | Once a minute: N should be close to frame rate x 60; X is the cost of writing the pose |
| `HMD: perf: ... pose N per second (...)` | Once a minute: the HMD cockpit device's cost, poses received per second and the read mode |
| `HMD: pose file: the kept-open read handle missed records` or `following the record stream given up` | The cockpit's kept-open read handle does not see new data, so it switched to reopening by itself; the display is not affected. Please send these lines to the author |
| `launch zone data present: RAERO ... RPI ... RTR ... RMIN ... m, radar range ... m` | FC3's launch zone (the range scale's data) and the radar's range setting, received for the first time |
| `launch zone fields: ...` | Logged once at the same time: every field of FC3's launch zone, the lock record and the sight table, to find out whether FC3 hands out other numbers too (the HUD's time to intercept, for one); please send it to the author if you see it |
| `launch zone: a target has been locked for 10 s without DLZ data in its record` | Still no launch zone 10 s after a lock, so the range scale cannot appear; please send this line to the author |
| `HMD: range bar: shown` / `HMD: range bar: hidden: ...` | The range scale appeared or was hidden, followed by the reason, e.g. no locked target, no launch zone (locked, but FC3 gave no zone), no status data (export data interrupted) |
| `HMD: range bar, last 60 s: ...` | Once a minute: time spent in each range-scale state |
| `HMD: range bar scale: N NM (...)` | When the source of the scale's top changes: the radar's range setting (as the HUD), AIM-9 fixed 10 NM, or automatic |
| `HMD: range bar data: own ... ft Mach ...; target ... NM closing ... kt; RAERO ... RPI ... RTR ... RMIN ... NM; scale ... NM (...); shoot ...` | Every 10 s while the range scale shows: own altitude and Mach, target range and closure, the four ranges, the scale and the shoot cue. If the range scale seems to disagree with the HUD, send the author these lines with a HUD screenshot from that moment |
| `locks: TWS, N records, primary #1 (...): ...` | Several targets designated in TWS: FC3's target list and the primary target the mod chose |
| `weapon: CurrentStation ...` | The selected station changed |
| `launch: AIM-120 at ... estimated time of flight ... ; HUD target now #n` | One line per launch: the estimated time of flight, and which target the mod stepped to with the HUD |
| `launch probe: LoGetWorldObjects('ballistic') ...` | At the first two launches: whether DCS lists missiles in flight; if the number is not 0, please send it to the author |
| `missile n (...): ... s after launch; estimate at launch ... s` | One line when each missile ends; if the target was shot down, "after launch" is the actual time of flight, to compare with the estimate at launch |

**When you report a problem to the author**: search DCS user folder/Logs/dcs.log for F15DL and include the relevant lines and a screenshot; for radar problems also include Logs/F15DL_radar_trace.tsv and F15DL_modes_seen.txt. If the range scale disappears unexpectedly, just send the author your dcs.log - no further description needed. The mod writes only a few diagnostic files, so there is no need to copy anyone's whole Logs folder.

## 10. Uninstalling

**With the uninstaller**: close DCS, double-click Uninstall.cmd and choose the DCS user folder you installed into. It removes the mod's files (including F15DL_bullseye.lua in Scripts/Hooks), restores the files the installer replaced, removes only the mod's Export.lua block (content other mods added later is kept) and deletes mod folders left empty.
If you changed any of the mod's files after installing, the uninstaller stops instead of overwriting your changes; check them and back them up first. The backups of the original files are in DCS user folder/.F15DL-Package/backups.
The alignment file Config/F15C_DL_calibration.lua and your own geometry_user.lua, threat_user.lua, export_user.lua and hmd_user.lua are not deleted; remove them by hand if you no longer need them. The F15DL_* files in Logs are small runtime files that you can also delete by hand.
Quaggles is a shared dependency and stays when you uninstall this mod. Once you are sure no other mod (such as MiG-29S SA) needs it, you can remove it from the game installation folder's Scripts/Hooks yourself.

**By hand**: delete Mods/tech/F15C_DL, Scripts/Hooks/F15DL_bullseye.lua and the F15DL block in Export.lua from the DCS user folder, and the twenty-nine commands from the input tables. If an input file holds other custom commands, do not delete the whole file.

## 11. Sharing

Please share the whole ZIP, or a link to the GitHub Releases page, with the guides, the installer and the third-party licence; do not share just the Mods folder. Misuta-T allowed this mod to use the IEWS display model and textures; please do not take them out and pass them on separately.
The package contains no personal Export.lua, account data, hardware bindings, logs or alignment files.
package-manifest.json lists the hash of every file to detect missing or damaged files. It is not a digital signature and does not replace judging whether you trust where the package came from.
