# 扩展加载与新核心布局

新月杀 v0.5.28 默认使用本体自带的 Lua 和 QML。启用外置核心后，`ModManager:loadPackages` 先切回运行时根目录加载扩展，再进入核心目录。引擎随后调用已登记的 `postLoad` 回调。此时首次执行 `require("packages.ziqiao_hanjin...")` 会从核心目录查找，即使运行时根目录下的文件存在，也会报 `module ... not found`。扩展加载前，引擎已将全局 `package` 置空。

## 客户端查询模块

[引擎的 ModManager](https://github.com/Qsgs-Fans/FreeKill/blob/v0.5.28/lua/core/mod_manager.lua) 在加载扩展前标记 `UsingNewCore`。[客户端查询入口](../../../pkg/ziqiao_mode/client_util.lua) 根据该标志使用与当前 `LunarLtk/LtkLuaUtil.qml` 相同的模块名。

| 当前核心 | 界面和汉晋共用的模块 |
| --- | --- |
| 本体内置 | `ltk.client.util` |
| 外置 | `packages.freekill-core.ltk.client.util` |

Lua 按模块名缓存对象。两份代码都存在时，先尝试任一路径都可能成功，却会把头像、武将筛选、卡牌和目标提示挂在界面没有使用的表上。客户端在加载期选定唯一的查询表，测试及房间记录采集也从同一入口取得它。开发脚本不再向 `lua/lib` 写入转发模块。

## 房间回调

[外置核心](https://github.com/Qsgs-Fans/freekill-core#readme)可以独立更新，同一版本的本体可能搭配不同的房间接口。汉晋按房间已登记的回调接入，共用技能结算和状态恢复逻辑。以[霸者求贤状](generals/quan/em-wei001.md#em-wei001-banner)为例，内置核心与外置 `37510743` 会把预亮请求转交角色。外置 `cb0edc6d` 的房间会先过滤暂时收起的暗将技能。仅在房间已开放 `client_callbacks.prelight` 时，[预亮模块](../../../pkg/ziqiao_mode/rules/skill_prelight.lua)才在这个入口处理晚到的选择。更新核心时需核对房间回调的参数、控制权和可见性校验，并通过实际登记的入口复验。

## 模块加载与注册

- 武将包在加载时解析技能来源标签、翼从来源与版本模块。实际登记仍在 `postLoad`，此时武将、技能骨架和牌原型已安装。兵情篇也在此时登记君主版本和弩包的统领来源。[兵情篇包入口](../../../pkg/ziqiao_bingqing/init.lua)
- 魏君主工具模块在加载时提供技能来源查询。涉及核心 `ServerPlayer` 的接线留在 `postLoad`，此时可从核心目录加载该类，标准包的技能也已安装。
- 模式包提前加载模式工厂和客户端类。`postLoad` 先确认国战模式已注册，再安装势力查询及建国规则，创建汉晋大合集、平行时空和锁定势力国战并接入房间页面。[模式入口](../../../pkg/ziqiao_mode/init.lua)
- 卡牌包在加载时取得 `packages.hegemony.util`，等包安装完成后再通过上游接口登记合纵牌。

工作目录由引擎管理。如果回调中途抛错，引擎会跳过后续回调。把目录切换和恢复分放在两个回调中，会让后续客户端或服务端入口从错误目录加载。新增回调时，应在扩展加载期间解析模块，把依赖已安装包的注册操作放在回调内。

## 验收

将同一份 ZIP 分别解压到两份干净的 v0.5.28 本体中，均安装锁定的国战和公共库。一份不装外置核心，另一份启用待测的外置核心。直接使用原生 `--testfile`，不执行开发同步。核对 `UsingNewCore` 与预期相符，再执行[加载测试](../../../tests/smoke.lua)和客户端组。加载测试检查界面的查询表与汉晋使用的表为同一对象，并验证客将头像指向本扩展。外置核心还应检查 `postLoad` 中的技能来源标签、合纵牌和房间模式登记。
