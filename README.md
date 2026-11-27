# F-15C DL

DCS World 中 Flaming Cliffs F-15C 的插件：把仿 F-15E 的 SIT（态势）数据链页画在左下 PACS 屏上，并增加一个头盔显示器（HMD）。只用 Lua 和 DCS 标准导出接口，不改游戏文件，不需要 unsafe API，多人服务器不会因此出现红盾。

*English: a mod for the Flaming Cliffs F-15C in DCS World. It draws an F-15E-style SIT (situation) page with radar and datalink contacts over the PACS display, and adds a helmet display with target symbols, a TD box, a locator arrow and a missile range bar. Lua only and the standard Export API: no game files changed, no unsafe API, so no red shield in multiplayer. The datalink picture follows the server's export permissions. Player documentation is in Chinese (`pkg/安装使用说明.md`); release notes in English are in `CHANGELOG.md`.*

![SIT 页](docs/sit_page.png)

![HMD（F-15E 版面，TWS 连射3枚后）](docs/hmd_f15e_style.png)

两张图都是离线模拟环境的渲染（屏框是示意），不是游戏截图。

## 功能

**SIT 页（PACS 屏）**
- 本机雷达和数据链目标：敌机、友机、身份不明、本机编队成员和舰船；实线表示本机雷达也看得到，虚线表示只有数据链看得到；标出高度和航向。
- 防空威胁圈、航路、靶眼及方位距离读数；罗盘圈，量程 5—320 海里。
- 雷达光标（TDC）同步画在 SIT 上，旁边是光标处的高度覆盖范围，便于在雷达显示器上找到数据链目标。
- 主目标信息块（身份、机型、高度、地速），以及箔条、红外弹和导弹数量。

**头盔显示器（HMD，版面仿 Modern F-15E 的 A/A 画面）**
- 目标符号钉在目标的真实方位；当前目标的 TD 框（下方星号=可以发射）和视场外的指向箭头；框住的空速、高度、航向，左下武器/马赫/G，右下距离/时间/靶眼；选 AIM-120 时有 ASE 圈。
- 导弹射程刻度：最大射程、可能命中射程、不可逃逸区、最小射程、目标距离和接近率，数值取自 FC3 为当前导弹和目标算好的发射区，与 HUD 同源；TWS 连射时跟着 HUD 每发射一枚换到下一个指定目标。
- 导弹时间（估算）：发射前显示若此刻发射的飞行时间；发射后每个被攻击目标下方显示我方导弹预计命中前的秒数（AIM-120 主动后加 A）。导出接口拿不到飞行中的导弹，这些时间按发射时刻、目标运动和以 FC3 最大射程校准的导弹模型估算。
- 透过 HUD 看时数据块自动消隐，低头看座舱仪表时整体消隐。

**安装器**：CMD / PowerShell，一键安装和卸载，带备份和失败回滚；保留 Export.lua 里其他插件的内容和已有键位。键位通过 Quaggles Input Command Injector 加进游戏的控制设置。

## 下载与安装

在本仓库的 **Releases** 页下载 `F15C_DL_v<版本>_Release.zip`，解压后运行 `Install.cmd`。安装、键位、对准和排错见 [安装使用说明](pkg/安装使用说明.md)（发布包里另有 HTML 和 TXT 版）。

## 数据来源与限制

- 服务器允许导出对象时，用全图空中单位按阵营模拟数据链图像（L16）；不允许时只有本机雷达目标（RDR ONLY）。插件不会绕过服务器的导出权限。这只是模拟，并不等同于真实 F-15C 的 FDL / Link 16。
- 只适用于 FC3 的 F-15C，不适用于 F-15E 或引用 F-15C 座舱的改装机。
- 哪些已经在 DCS 里验证、哪些还没有，见 [pkg/PACKAGE_CHECKS.txt](pkg/PACKAGE_CHECKS.txt) 的 FIELD 和 NOT DONE 条目。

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
| `src/SavedGames/Mods/tech/F15C_DL/` | 插件本体：导出脚本（`export/`）、座舱设备和显示页（`Cockpit/Scripts/`） |
| `src/SavedGames/Scripts/Hooks/` | Saved Games 钩子：任务靶眼坐标、单机/多人状态 |
| `src/SavedGames/InputCommands/` | 键位表（SIT 15 条，HMD 4 条） |
| `pkg/` | 安装和卸载脚本、使用说明、版本说明、检查记录 |
| `third_party/quaggles/` | Quaggles Input Command Injector（MIT） |
| `tests/` | 在 DCS 之外运行插件的模拟和检查 |
| `docs/` | 说明用图片 |

## 第三方与声明

- [Quaggles Input Command Injector](https://github.com/Quaggles/dcs-input-command-injector) 1.1.0，MIT 许可证（`third_party/quaggles/LICENSE`），未作修改。
- DCS World 是 Eagle Dynamics SA 的商标。本项目与 Eagle Dynamics 无关，不包含其任何文件。
