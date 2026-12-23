# F-15C DL

**中文** | [English](README.en.md)

DCS World 中 Flaming Cliffs F-15C 的插件：左下 PACS 屏上的仿 F-15E 页面（SIT 态势数据链页、叠在 DCS 自带航图上的 TSD 页、ARMT 外挂页，屏幕按钮可以点击），右上 IEWS 屏的 RWR、ADI 和 ENG 页，左上叠加数据链的仿 BMS 外观 VSD，以及仿 Modern F-15E 的头盔显示器（HMD）。只用 Lua 和 DCS 标准导出接口，不改游戏文件，不需要 unsafe API，多人服务器不会因此出现红盾。

![SIT 页](docs/sit_page.png)

![右上 IEWS 屏：RWR、ADI、ENG 页](docs/iews_pages.png)

![左上 VSD（插件自绘选项）：数据链画面、仅雷达](docs/vsd_page.png)

![HMD（F-15E 版面，TWS 连射3枚后）](docs/hmd_f15e_style.png)

图都是离线模拟环境的渲染（屏框和按钮是示意），不是游戏截图。

## 功能

**PACS 屏（左下 MPCD）**
- 屏幕四周 20 个按钮可以用鼠标点击（F-15E 编号），底部三个按钮切换 ARMT / SIT / TSD 三个页面。
- TSD 页：SIT 的全部符号叠在当前战区的 1:100 万航图上，机头朝上，带量程圈、北向标和航向框，地图亮度可调。航图在进座舱时从玩家自己的游戏目录读取（DCS 自带的 Raster Charts），插件不附带任何地图文件。
- ARMT 页：一比一照 FC3 原版 PACS 外挂页（手册图 23）：挂架油箱、炮弹、干扰弹、8 个导弹挂点的状态和型号。

**SIT 页**
- 本机雷达和数据链目标：敌机、友机、身份不明、本机编队成员和舰船；实线表示本机雷达也看得到，虚线表示只有数据链看得到；标出高度和航向。
- 防空威胁圈、航路、靶眼及方位距离读数；罗盘圈，量程 5—320 海里。
- 雷达光标（TDC）同步画在 SIT 上，旁边是光标处的高度覆盖范围，便于在雷达显示器上找到数据链目标。
- 主目标信息块（身份、机型、高度、地速），以及箔条、红外弹和导弹数量。

**头盔显示器（HMD，版面仿 Modern F-15E 的 A/A 画面）**
- 目标符号钉在目标的真实方位；当前目标的 TD 框（下方星号=可以发射）和视场外的指向箭头；框住的空速、高度、航向，左下武器/马赫/G，右下距离/时间/靶眼；选 AIM-120 时有 ASE 圈。
- 导弹射程刻度：最大射程、可能命中射程、不可逃逸区、最小射程、目标距离和接近率，数值取自 FC3 为当前导弹和目标算好的发射区，目标距离和接近率取自雷达，刻度上限是雷达距离档，和 HUD 一样；TWS 连射时跟着 HUD 每发射一枚换到下一个指定目标。
- 导弹时间（估算）：发射前显示若此刻发射的飞行时间；发射后每个被攻击目标下方显示我方导弹预计命中前的秒数（AIM-120 主动后加 A）。导出接口拿不到飞行中的导弹，这些时间按发射时刻、目标运动和以 FC3 最大射程校准的导弹模型估算。
- 透过 HUD 看时数据块自动消隐，低头看座舱仪表时整体消隐。
- 默认放大 1.5 倍，颜色和画法与 FC3 的 HUD 一样（绿色发光叠在画面上），线条加粗、文字加粗；大小、颜色、亮度都能在 hmd_user.lua 里调。

**HUD 遮光片**（选项，默认开启）：HUD 玻璃前加一层深色半透明的片，压暗 HUD 后面的天空，HUD 符号更清楚。

**右上 IEWS 屏**（选项，默认开启；可换回原版 TEWS）
- 显示屏取自 Misuta-T 的 F-15J IEWS 座舱 Mod（已获授权）；屏下按钮点击切换 RWR / ADI / ENG。
- RWR 页（F-15E TEWS 风格）：DCS 自己的 RWR 代码，搜索/锁定/导弹引导三种颜色，空中目标尖帽、最高优先级菱形、LAUNCH 闪烁，箔条/红外弹数量。需要服务器允许传感器数据导出。
- ADI 页（F-15E ADI 风格）：航向带和航路点方位、表速、迎角（和 HUD 一样的座舱单位）、高度、升降速度、条纹姿态球、坡度刻度、转弯和侧滑指示。
- ENG 页（F-15E ENGINE 风格）：两台发动机的转速、温度、油耗、喷口开度、滑油压力，以及按当前油耗和地速算出的剩余航程和时间。

**左上 VSD**（选项，三选一）
- 外壳参照 Falcon BMS 的 F-15C VSD（贴图自绘，未用 BMS 文件）。
- 默认：窗口里是 FC3 原版雷达画面（射程、导弹秒数都和 HUD 一致），数据链目标作为透明层叠在上面，放在 FC3 画 VSD 的同一个平面上，按 FC3 的 B 显示坐标对齐。
- 数据链目标按 F-15E 样式：友机绿圈、敌机红三角、不明黄方块，未锁定虚线、锁定实线、主要目标星号，上方标高度，下方标机型。
- 另可选插件自绘 VSD（按 F-15C VSD 手册复刻：B 显示网格、窗口 1—4、BIT 窗口、扫描范围、天线位置、高度覆盖、地平线、发射区和 ASE 圈），或完全用原版。

**安装器**：CMD / PowerShell，一键安装和卸载，带备份和失败回滚；保留 Export.lua 里其他插件的内容和已有键位。键位通过 Quaggles Input Command Injector 加进游戏的控制设置。

## 下载与安装

在 [Releases](https://github.com/Silencer1253/F15C-DATALINK-HMD/releases) 页下载 `F15C_DL_v2.0.0_Release.zip`，全部解压后运行 `Install.cmd`。从旧版本（1.x 或 0.9.x）升级时，先运行新包里的 `Uninstall.cmd`，再运行 `Install.cmd`。装了原版 F-15J IEWS Mod 的，请先停用它（本插件自带 IEWS 屏）。

安装、键位、对准、页面说明和排错见 [安装使用说明](pkg/安装使用说明.md)（发布包里另有 HTML 和 TXT 版）。英文版说明：[User Guide](pkg/User_Guide.md)。历次改动见 [CHANGELOG.md](CHANGELOG.md)。

## 数据来源与限制

- 服务器允许导出对象时，用全图空中单位按阵营模拟数据链图像（L16）；不允许时只有本机雷达目标（RDR ONLY）。插件不会绕过服务器的导出权限。这只是模拟，并不等同于真实 F-15C 的 FDL / Link 16。
- RWR 页需要服务器允许传感器数据导出，ARMT、TSD 地图定位和 ENG 页的发动机/燃油数据需要允许本机数据导出；单机都可以。
- TSD 地图大约占 330 MB 显存，可在选项里关闭。
- 只适用于 FC3 的 F-15C，不适用于 F-15E 或引用 F-15C 座舱的改装机。

## F-15C DL 2.0.0

## 致谢

### F-15J 座舱

本 mod 所包含的座舱由 **Misuta-T** 制作，经作者许可后整合并随本 mod 一同发布。

- **原 mod：** [F-15J Cockpit Mod for FC3 F-15C](https://files.digitalcombatsimulator.com/en/files/3350714/)
- **作者：** Misuta-T

座舱部分的一切成果归原作者所有。如需在您自己的项目中使用该座舱，请联系 Misuta-T，或参阅原发布页面。

衷心感谢 Misuta-T 慷慨允许本项目使用其作品！

## 从源码构建

```
pip install markdown
python3 build.py
```

输出在 `build/F15C_DL_v<版本>_Release/` 和同名 `.zip`，与 Releases 里的包相同。

离线检查（Linux）：`bash tests/run_all.sh`。需要 lua5.1、luac5.1 和 python3（含 numpy）；安装器检查另需 PowerShell 7（`pwsh`）。输入不在仓库里的步骤会显示 SKIP（座舱模型的几何数据、旧版本的发布包）。

## 目录

| 路径 | 内容 |
| --- | --- |
| `src/SavedGames/Mods/tech/F15C_DL/` | 插件本体：导出脚本（`export/`）、座舱设备和显示页（`Cockpit/Scripts/`）、选项页（`Options/`） |
| `src/SavedGames/Scripts/Hooks/` | Saved Games 钩子：任务靶眼坐标、单机/多人状态 |
| `src/SavedGames/InputCommands/` | 键位表（PACS 21 条，HMD 4 条，IEWS 3 条） |
| `pkg/` | 安装和卸载脚本、使用说明（中文、英文）、版本说明、检查记录 |
| `third_party/quaggles/` | Quaggles Input Command Injector（MIT） |
| `third_party/f15j_iews/` | F-15J IEWS 显示屏的模型（加了 20 个 PACS 按钮框）和贴图，Misuta-T 授权使用 |
| `tools/` | EDM 模型读取和拼接工具（加按钮框用） |
| `tests/` | 在 DCS 之外运行插件的模拟和检查 |
| `docs/` | 说明用图片 |

## 第三方与声明

- [Quaggles Input Command Injector](https://github.com/Quaggles/dcs-input-command-injector) 1.1.0，MIT 许可证（`third_party/quaggles/LICENSE`），未作修改。
- F-15J IEWS 座舱 Mod，作者 Misuta-T（https://atd-x.com/）：IEWS 显示屏的模型和贴图，经作者授权整合，请勿单独拆出分发。
- TSD 地图参考作者朋友的修改版 F15 DL 1.2，经授权收录；ARMT 页的轮廓用它武器页的青色。
- DCS World 是 Eagle Dynamics SA 的商标。本项目与 Eagle Dynamics 无关，不包含其任何文件（TSD 的航图和 RWR 代码表都在运行时从玩家自己的游戏目录读取）。
