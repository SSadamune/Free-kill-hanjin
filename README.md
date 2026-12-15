# 新月杀·国战的平行时空

《国战的平行时空》是由紫乔主持设计的 DIY 应变国战模式，在国战基础上加入汉、晋势力，以及统领能力、翼从效果和客将等机制。本扩展将它移植到新月杀。[设计专栏](https://www.bilibili.com/read/readlist/rl931960)

## 玩家安装与升级

1. 准备新月杀 v0.5.25，以及国战扩展 `hegemony` 和公共函数库 `utility`。项目验证过的依赖版本见[依赖锁定文件](dependencies.lock.json)。[新月杀官方发行页](https://github.com/Qsgs-Fans/FreeKill/releases/tag/v0.5.25)
2. 关闭新月杀。升级时先将原 `packages/qiao/` 和旧版 `packages/hanjin/` 移出游戏的 `packages/` 目录，避免保留已更名或删除的文件。
3. 将项目构建的 `qiao-*.zip` 解压到新月杀的 `packages/` 目录，确认存在 `packages/qiao/init.lua`，然后重新启动游戏。

由旧版 `hanjin` 升级时，基于旧程序 ID 或包名保存的收藏、禁将配置及录像不会自动迁移。仅开发运行时应用的计时、超时惩罚与本体适配见[开发环境说明](docs/development/environment.md#仅开发环境生效的本体适配)。

### 用客将插画作个人头像

在大厅「个人信息 → 头像」里输入 `qiao_guest__qun234`，点击「更新头像」即可使用刘夫人的客将插画。填回 `qiao_heg__qun234` 可恢复普通插画。其他武将也可将原 ID 的 `qiao_heg__` 换成 `qiao_guest__`，可用编号见[客将插画目录](image/generals/guest)。

个人头像独立于图鉴和房间的客将开关。服务器只保存头像 ID，其他玩家也要安装包含该头像的汉晋版本才能看到。使用原版 v0.5.25 时，请确认已安装并启用 [freekill-core](https://gitee.com/Qsgs-Fans/freekill-core)，汉晋客户端依赖其中的武将查询模块。

### 构建用户安装包

需要自行构建或校验 ZIP 时，按[发布指南](docs/development/environment.md#构建用户安装包)操作。

## 房间模式与设置

| 模式 | 建房用途 |
| --- | --- |
| 汉晋大合集 | 魏、蜀、吴、群固定为备选势力，可选纳入汉、晋。 |
| 平行全时空 | 可自定义备选势力、启用势力数和国战附加规则。 |
| 锁定势力国战 | 在「游戏模式选择」直接选择斗地主（3 人）、2v2（4 人）或人机对抗（2–10 人，至少一名真人和一名机器人）。[锁定势力规则](docs/rules/faction-ban.md#锁定势力) |

各模式共用汉晋武将和游戏牌，都可在「游戏设置 → 属性」调整选将数目和选将时长。汉晋大合集和平行全时空在「模式设置」提供君主升变选项。[君主升变规则](docs/rules/second-lord.md#升变与继位)

汉晋各模式默认关闭同名替换，同名武将牌分别参与发将。平行全时空可在「模式设置 → 国战模式规则」打开「开启同名替换」。[选将与将池规则](docs/rules/faction-ban.md)

斗地主可在「模式设置 → 地主特权」单独开关地主的两张额外备选武将牌、〖飞扬〗和〖跋扈〗、一枚野心家标记。前两项默认开启，标记默认关闭。

测试时可在汉晋大合集或平行全时空的公共游戏规则中开启「自由选将」。右键或长按候选武将可打开替换窗口，选择候选外武将或规则外组合。仍须提交两张不同的有效武将牌。[自由选将例外](docs/rules/faction-ban.md#测试用自由选将例外)

### 建房时提示模式查询错误

新月杀 v0.5.25 的建房和房间配置页会读取上次保存的游戏模式。该模式在当前服务器不可用时，可能弹出 `attempt to index a nil value (local 'm')`。关掉错误提示后，在「游戏模式选择」里重新点选「汉晋大合集」或另一个可用模式，再确认建房。玩家版的自动恢复依赖新月杀核心修复。

## 当前内容

| 内容 | 已接入 |
| --- | --- |
| 标准包 | 六势力共 90 张普通武将牌、14 种翼从。 |
| 君临天下 | 阵、势、变、权合计 48 张普通武将牌、4 张君主武将牌、6 种新增翼从。 |
| 君临天下·兵情篇 | 矢、弩合计 24 张普通武将牌、2 张君主武将牌、5 种新增翼从。发包收录六名普通武将、六位常规君主和野君司马懿，配套七面大旗及七件专属装备。[发包武将与技能](docs/development/implementation/generals/fa.md) |
| 君临天下·不臣篇 | 64 张普通武将牌、7 组专属野心家及效忠版、君董卓，以及四项统领能力。[武将与技能](docs/development/implementation/generals/buchen.md) |
| 纵横捭阖 | 六势力十二名武将、24 项武将技能，以及可授予的六张纵横技能卡。[武将与技能](docs/development/implementation/generals/zongheng.md) |
| 汉晋牌堆 | 162 个基础牌位、12 张替换牌、7 张游戏外势力锦囊。正式牌包含 14 张君主装备。[牌表及接线](docs/development/implementation/card-deck.md) |

君主武将牌通过升变或继位取得。逐将和翼从索引见[实现导航](docs/development/implementation/README.md#武将与翼从)，当前验收、暂行裁定和人工待复测项见[开发状态](docs/development/status.md)。

## 文档与开发

- [文档导航](docs/README.md)汇集项目愿景、资料来源、规则与开发入口。
- [项目设计与裁定](docs/rules/README.md)记录已确认的汉晋差异和逐将裁定。[《汉晋规则集》工作底稿](rulebook/README.md)收录基础条文与汉晋改编。
- [Windows 开发环境与发布](docs/development/environment.md)提供依赖安装、启动、测试和打包命令。
- [开发指南](docs/development/README.md)和[项目约定](AGENTS.md)说明开发、AI 协作和文档维护流程。

正式加载从 [init.lua](init.lua) 开始。`pkg/` 存放模式、武将和卡牌，`image/` 和 `audio/` 存放随包发布的资源，`assets/` 归档外部参考和素材原稿。`tests/`、`scripts/` 和 `.dev/` 供本地开发使用。
