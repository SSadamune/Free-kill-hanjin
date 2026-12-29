# 实现与验证导航

按正式扩展的登记和接线整理。游戏语义见[项目规则](../../rules/README.md)与[规则集底稿](../../../rulebook/README.md)。[开发状态](../status.md#当前验收基线)记录当前验收基线。[共享验证证据](generals/verification-evidence.md)保留各 PR 最终交付的验收范围、命令和环境。

## 基础机制

| 职责 | 实现入口 |
| --- | --- |
| 房间与开局 | [模式设置、选将和后置位手气卡](mode-rules.md#房间与开局) · [势力禁选](faction-ban.md) · [客将、配将与重抽](guest-factions.md) · [延迟确定势力](deferred-kingdom.md) · [配将体力](mode-rules.md#配将体力) |
| 势力与身份 | [人数上限与首次奖励](mode-rules.md#势力与身份) · [野心家效忠](wild-allegiance.md) · [第二君主升变与继位](second-lord.md) |
| 武将牌与技能来源 | [明暗置接线](mode-rules.md#明暗置) · [交换与后天附将技能](general-exchange.md) · [变更、移除与武将弃牌堆](general-exchange.md#变更移除与武将弃牌堆) · [牌类标记生命周期](general-exchange.md#牌类标记生命周期) · [统领能力与翼从效果](commander-retinue.md) |
| 对局时序与状态 | [轮次、回合、阶段与死亡](mode-rules.md#轮次回合阶段与死亡) · [移出游戏](mode-rules.md#移出游戏) · [阵法召唤](mode-rules.md#阵法召唤) · [标记上限](mode-rules.md#标记上限) |
| 机器人玩家 | [出牌、技能与助战决策](robot-ai.md) |
| 用牌与结算 | [用牌目标](card-use-targets.md) · [额外目标](extra-targets.md) · [多次结算](card-resolution.md) · [自由用牌](mode-rules.md#自由用牌) · [拼点入口](mode-rules.md#拼点入口) · [只能当](only-as.md) · [应变](adaptation.md) · [鏖战](battle-royal.md) |

## 武将与翼从

- **标准包**　[汉势力](generals/han-standard.md) · [魏势力](generals/wei-standard.md) · [蜀势力](generals/shu-standard.md) · [吴势力](generals/wu-standard.md) · [群势力](generals/qun-standard.md) · [晋势力](generals/jin-standard.md)
- **君临天下**　[阵包](generals/zhen.md) · [势包](generals/shi.md) · [变包](generals/bian.md) · [权包](generals/quan.md) · [矢包](generals/shi-vector.md) · [弩包](generals/nu.md) · [发包](generals/fa.md) · [不臣篇](generals/buchen.md)
- [翼从专属技能](generals/retinues.md)
- [隐世·妙仙的隐士](generals/yinshi.md)
- [纵横捭阖](generals/zongheng.md)
- [SP 武将](generals/sp.md)
- [隐世·妙仙的普通武将](generals/miaoxian.md)

<a id="效果分类"></a>

## 技能按效果检索

- [伤害、体力与死亡](skill-effects.md#伤害体力与死亡)　伤害与回复、体力及上限变化、濒死与死亡结算。
- [牌资源与授技](skill-effects.md#牌资源与授技)　摸弃移配、手牌上限、旗与标记、授予技能。
- [转化与生成用牌](skill-effects.md#转化与生成用牌) · [虚拟牌与实体牌的对应关系](skill-effects.md#虚拟牌与实体牌的对应关系)　牌的转换、使用或打出、生成虚拟牌。
- [用牌目标与距离](skill-effects.md#用牌目标与距离)　主动与额外用牌、目标增减、距离与次数修正。
- [阶段与回合流程](skill-effects.md#阶段与回合流程)　阶段替换、跳过、重排及额外阶段。
- [拼点](skill-effects.md#拼点)　发起拼点、修改点数、取得拼点牌与胜负分支。
- [判定与花色](skill-effects.md#判定与花色)　判定、改判、获得判定牌与花色过滤。
- [配将体力](skill-effects.md#配将体力)　配将时的武将牌体力贡献修正。
- [选将与起始手牌](skill-effects.md#选将与起始手牌)　隐士候选、改座、提前发牌、重摸及个人选将范围。

## 卡牌、客户端与加载

- [牌堆和正式卡牌](card-deck.md) · [君主装备](card-deck.md#君主装备) · [装备牌面核对](card-deck.md#装备牌面核对) · [势力锦囊](card-deck.md#势力锦囊)
- [技能界面与请求](skill-ui.md) · [角色获得的衍生技能](skill-ui.md#角色获得的衍生技能) · [国战标记与大旗说明](skill-ui.md#国战标记与大旗说明) · [客将插画接线](../guest-illustrations.md) · [扩展加载与新核心布局](extension-loading.md)
- [图鉴署名与文字台词](skill-ui.md#图鉴署名与文字台词) · [专栏整理稿](../../../assets/bilibili%20articles/generals/武将资料-完整版.json)

## 共享验证证据与历史记录

- [共享验证证据](generals/verification-evidence.md)按机制汇集各 PR 的最终验收。阵包、势包共同引用[集成验证](generals/verification-evidence.md#阵包与势包分批验证)。
- [开发状态](../status.md)记录现行实装、当前验收及待办。[测试规范](../testing.md)说明入口和验证分层。[故障案例](../lessons.md)记录可复用的故障根因。

## 分类与检索约定

项目文档和 PR 正文中的技能名用〖〗，例如〖狂骨〗。牌名用【】，例如【杀】。装备牌及其装备技能按指代区分，例如“装备【飞龙夺凤】”和“发动装备技能〖飞龙夺凤〗”。逐字引用牌面和外部资料时保留原文。

1. **新增或调整武将。** 首页按武将所属内容包组织。标准包按汉、魏、蜀、吴、群、晋列出势力，君临天下按阵、势、变、权、矢、弩、发列出同级子包。首页只列分组和链接，实装或审阅状态写在相应子页。共用程序加载包、开发批次和测试不改变内容归属。在所属子页按编号增加「编号｜武将｜技能」行。技能按卡面顺序链接，关联、派生技能及专属旗、标记列在卡面技能之后并注明关系。
2. **在分包内按武将维护。** 每张武将牌在所属分包目录有一份逐将页，例如 `generals/standard/han001.md`。按卡面顺序设立技能或效果小节，旗、标记和派生效果归所属武将。翼从在所属分包建立 `retinue-<兵种>.md`。同文共享技能只在主来源武将页写完整说明，其他武将页链接到对应段落。多个机制分支放在本技能小节下。保留以牌面编号和技能顺序组成的锚点，例如 `#han001-1`、`#han016a-1`，运行时 ID 使用实际值。君主版用 `#em-wei001-1` 这类锚点，翼从用稳定的兵种名。按效果检索只维护分类和直达技能或效果段落的链接。
3. **新增公共机制、卡牌或客户端接线。** 先查对应职责组及已有记录。公共模块记录入口、调用双方、数据、时机与正式加载。具体技能写本身如何调用、复核和处理特殊分支。客户端、卡牌内容及加载进入各自分类。部分接入或尚未验证时具体写出对应路径。
4. **原位同步当前结论。** 更新主记录、受影响索引和[开发状态](../status.md)。共享验收按[记录粒度](../README.md#记录粒度)汇总同一 PR 的有效结论，集中在[共享验证证据](generals/verification-evidence.md)。移动内容后修复入站链接或保留锚点。用一次实际检索复核武将条目和公共机制。规则确认、正式接入、自动化和人工验收分别记录。

### 技能与专属效果条目

| 字段 | 内容 |
| --- | --- |
| **标识与依据** | 名称、所属武将及版本、运行时 ID、源码和项目规则。逐字引用对应牌面文字，用 Markdown 引用块并链接到原始图片、文字提取或外部资料的具体位置，文件链接使用正式文件名。核对正式加载后的说明。遇到异文时记下当前显示、原文与采用依据，缺少可核实来源时注明哪一条原文待核。 |
| **实现与接口** | 用完整句子写清谁在何时发动、验证哪些条件、选择什么、怎样支付和结算。事件名及 API 放在对应步骤中。涉及选牌和正式执行两步时分别写明，明确角色指代和服务端再次校验。明暗置、持续状态和多技能来源要写清归属、迁移和清理。 |
| **验证依据** | 链接能支持结论的用例，说明走了哪个入口、断言什么、是否有预设结果或请求替身。把离屏界面和真人操作实测的范围写清，整包通过数引用历史证据。 |
| **未完成与边界** | 写出与该条特有的暂行口径、限制或待验证场景。通用人工验收范围引用[开发状态](../status.md#当前验收基线)。 |

简单条目见[英姿](generals/standard/wu005.md#wu005-1)。它用一段写出摸牌事件和手牌上限，并指向两项断言。复杂条目见[穿心](generals/shi/qun024.md#qun024-1)，它沿候选产生、请求、变更成功或否则分支展开，并链接来源同步。写清按步骤支付的例子见[骁果](generals/standard/wei016.md#wei016-1)。
