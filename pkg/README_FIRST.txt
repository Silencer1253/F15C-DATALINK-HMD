F-15C DL 2.0.0 / installer revision 1
https://github.com/Silencer1253/F15C-DATALINK-HMD

[中文]
Flaming Cliffs F-15C 的插件：左下方 PACS 屏上的仿 F-15E 页面（SIT 数据链页、叠在 DCS 自带航图上的 TSD 页、ARMT 外挂页，按钮可以点击），右上 IEWS 屏的 RWR、ADI 和 ENG 页（IEWS 屏取自 Misuta-T 的 F-15J IEWS Mod，已获授权）、左上 VSD（FC3 原版雷达画面叠加数据链层），以及仿 Modern F-15E 的头盔显示器（HMD）。

安装：先把整个 ZIP 全部解压，再双击 Install.cmd；不要在压缩软件里直接运行。Install.cmd、所有 PS1、SavedGames 和 DCSWorld 必须在同一层。安装器会列出检测到的 DCS 目录，回车即选第一项。
从旧版本（1.x 或 0.9.x）升级：先运行本包的 Uninstall.cmd 卸载旧版，再运行 Install.cmd；键位绑定、对准文件和 *_user.lua 都会保留。装了原版 F-15J IEWS Mod 的请先停用它。
装好后：PACS 屏和右上屏的按钮直接用鼠标点；也可以在 设置 → 控制 → F-15C 里搜索 “F-15C DL” 绑键。首次进座舱看一眼画面是否贴合 PACS 屏，一般不需要对准。选项在 设置 → MODS → F-15C DL（右上屏用 IEWS 还是原版 TEWS、TSD 地图开关、VSD、HUD 遮光片）。HMD 的大小、颜色和亮度可以在 hmd_user.lua 里调（说明第七节）。
只支持 FC3 F-15C。不修改 autoexec.cfg、MissionScripting.lua，不需要 unsafe API；保留其他 Export 内容和个人硬件绑定；可与 MiG-29S SA 插件同时安装。
完整说明：安装使用说明.html（另有 .md 和 .txt 版）。

[English]
A mod for the Flaming Cliffs F-15C: F-15E-style formats on the lower-left PACS display (SIT datalink page, TSD over DCS's own charts, ARMT stores page; clickable buttons), RWR, ADI and ENG pages on the upper-right IEWS display (from the F-15J IEWS mod by Misuta-T, with permission), a VSD on the upper left (FC3's radar picture with a datalink layer), and a helmet display (HMD) modelled on the Modern F-15E.

Install: extract the WHOLE zip first, then double-click Install.cmd; do not run it from inside an archive program. Install.cmd, the PS1 files, SavedGames and DCSWorld must stay in the same folder. The installer lists the DCS folders it finds; press Enter for the first one.
Upgrading from an earlier version (1.x or 0.9.x): run this package's Uninstall.cmd first, then Install.cmd; key bindings, the alignment file and *_user.lua files are kept. Disable the original F-15J IEWS mod if you have it.
After installing: click the PACS and IEWS display buttons with the mouse, or bind keys under Options > Controls > F-15C (search for "F-15C DL"). On the first flight check that the page sits on the PACS glass - alignment is rarely needed. Options are under Options > MODS > F-15C DL (IEWS display or stock TEWS, TSD map on/off, VSD, HUD filter). The HMD's size, colour and brightness can be set in hmd_user.lua (guide, section 7).
FC3 F-15C only. Does not touch autoexec.cfg or MissionScripting.lua and needs no unsafe API; other Export.lua content and your hardware bindings are kept; can be installed together with the MiG-29S SA mod.
Full guide: User_Guide.html (also as .md and .txt).
