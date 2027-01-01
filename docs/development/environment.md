# Windows 开发环境与发布

以下命令均在本项目根目录运行。开发流程、协作和验收规范见[开发指南](README.md)。

## 1. 获取项目并安装工具

安装 Git、Python 3 和解压工具，确保终端可以运行 `git`、`python`。克隆本项目后，用 VS Code、Cursor 或其他编辑器打开项目文件夹。

```powershell
git clone https://github.com/SSadamune/Free-kill-hanjin.git
cd Free-kill-hanjin
```

VS Code 和 Cursor 可安装 Lua 扩展（`sumneko.lua`），用于语法提示和 API 补全。项目已提供 Lua 5.4 配置及编辑器任务。

## 2. 安装新月杀本体

下载 Windows 发行包 `FreeKill-v0.5.28.7z`，解压到项目内，使游戏程序的路径如下。[新月杀 v0.5.28 官方发行页](https://github.com/Qsgs-Fans/FreeKill/releases/tag/v0.5.28)

```text
.dev/runtime/FreeKill-release/FreeKill.exe
```

发行包自带开发所需的 `lua/`、`ltk/` 和基础卡牌代码，编辑器会从中读取 API。[FreeKill v0.5.28 源码](https://github.com/Qsgs-Fans/FreeKill/tree/v0.5.28)

切换到 `ziqiao_hanjin` 时，请重新解压干净的开发本体，再安装依赖。旧开发目录中可能留有旧版扩展和本体补丁，开发脚本不会自动迁移它们。

默认在内置核心上开发。验证外置核心时，另备一份干净本体，在 `packages/freekill-core` 安装待测版本并保留 Git 信息。两种环境均使用同一个扩展包，不需要在本体中补写 Lua 文件。详见[双核心验收](implementation/extension-loading.md#验收)。

## 3. 安装国战依赖

运行安装脚本，将缺少的国战扩展及公共函数库安装到锁定版本。

```powershell
python scripts/setup_dependencies.py
```

| 依赖 | 来源 | 安装位置 |
| --- | --- | --- |
| 国战扩展 | [hegemony](https://gitee.com/qsgs-fans/hegemony) | `.dev/runtime/FreeKill-release/packages/hegemony/` |
| 公共函数库 | [utility](https://gitee.com/qsgs-fans/utility) | `.dev/runtime/FreeKill-release/packages/utility/` |

运行时版本和依赖提交见[依赖锁定文件](../../dependencies.lock.json)。已有依赖存在本地修改或版本不符时，脚本会停止并报告情况。仅核验时使用 `python scripts/setup_dependencies.py --check`。要查阅应变的上游参考源码，可用 `python scripts/setup_dependencies.py --references` 安装到 `.dev/reference/`。

## 4. 启动游戏

安装目录、ZIP 顶层目录和扩展注册名统一使用 `ziqiao_hanjin`。Lua 模块从 `packages.ziqiao_hanjin.pkg` 加载，扩展分组用 `Fk.extensions.ziqiao_hanjin` 查询。分包、模式、武将、技能和资源的程序 ID 使用 `ziqiao` 前缀，例如 `ziqiao_generals` 和 `ziqiao_heg__han001`。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/dev.ps1 -Action play
```

启动脚本会检查运行时和依赖，将正式扩展文件同步到 `.dev/runtime/FreeKill-release/packages/ziqiao_hanjin/`，再启动游戏。建房入口见[房间模式与设置](../../README.md#房间模式与设置)。

## 仅开发环境生效的本体适配

开发同步、启动和测试脚本会在 `.dev/runtime/FreeKill-release/` 内应用适配。

- 单人启动服务器时，操作时间默认“无限”，可手动改为有限秒数，并免除操作超时踢出惩罚。
- 建房和房间配置共用的模式选择页会先检查上次保存的模式。模式已不可用时，改用当前列表中的第一个模式；列表为空时禁用确认。人数和模式设置只查询初始化后选中的有效模式。离屏回归为 `python scripts/check_locked_factions_ui.py --development`。

计时适配由 `scripts/prepare_runtime.py` 安装，覆盖运行时根目录和 `packages/freekill-core` 中已安装的核心。适配会影响该开发版中的其他游戏模式，关闭游戏后仍保留。重新安装相应核心可恢复官方文件。

**上述适配仅供本地开发使用，用户安装平行时空扩展后仍使用其新月杀本体原有的操作时间和超时惩罚机制。**

## 日常开发与测试

在本仓库修改源文件。关闭开发版游戏后重新运行启动命令，同步会按相对路径覆盖开发版 `packages/ziqiao_hanjin/` 中的对应文件。删除或重命名源文件后，仍需核对并清理开发副本中的旧文件。

测试前关闭开发版游戏。开发期间只运行与本次修改相关的定向测试。以下示例检查 Lua 语法并运行应变专项。

```powershell
python scripts/check_lua.py
python scripts/test.py --file tests/adaptation.lua
```

仅在 PR 全部任务完成、准备请求审阅（Request review）时，才按[测试规范](testing.md#按改动选择测试)运行以下全量命令。各组时间预算、日志和失败重跑命令见[全量分组与重跑](testing.md#全量分组与重跑)。

```powershell
python scripts/test.py
```

测试入口会对共享运行时加进程间锁，占用时立即报告，不与另一轮测试同时同步或执行。新套件模板、公共夹具、请求辅助和串行调度要求见[测试规范](testing.md)。这些工具仅供开发，不进入用户安装包。

VS Code 和 Cursor 的“终端 → 运行任务”提供启动、同步和语法检查等操作。其中“平行时空：运行自动化测试”会执行全量测试，开发期间请在终端用 `--file` 或 `--group` 指定范围。界面、联网和断线重连表现仍需在游戏客户端人工验证。

## 构建用户安装包

跨仓库预演、测试附件、正式标签与回退见[汉晋发行维护](release.md)。

```powershell
python scripts/build_release.py
```

也可在 VS Code 的“终端 → 运行任务”中选择“平行时空：构建用户安装包”。

生成 `.dev/dist/ziqiao_hanjin-YYYY-MM-DD-<短哈希>.zip`，文件名使用构建当天的本地日期和当前 Git `HEAD` 的短哈希。Windows 上构建成功后会自动在资源管理器中打开 `.dev/dist/`。安装方法见[玩家安装与升级](../../README.md#玩家安装与升级)。

用 `python scripts/verify_image_assets.py --release` 校验当天、当前提交的安装包。校验其他构建时，在 `--release` 后传入 ZIP 路径。

构建脚本从项目中的 `init.lua`、`pkg/`、`image/`、`audio/` 打包，排除开发脚本、测试、原素材和 `.dev/` 环境，确保本体适配与用户安装包隔离。

武将 ID 和资源路径见[资源规范](assets.md#默认图片)。

## 开发参考

- [新月杀拓展之书](https://fkbook-all-in-one.readthedocs.io/zh-cn/latest/for-creators/anhe/index.html)

教程部分章节可能过时，API 用法请结合当前游戏自带代码核对。
