# 规则资料编纂

[编纂指南](README.md) · [条文索引](../../rulebook/index.md) · [规则集与程序对照验收](../development/status.md#规则集与程序对照验收)

## 编纂范围

| 资料 | 当前角色与完成度 |
| --- | --- |
| `assets/docs/rules/` | 外部来源副本；日常条文引用已转到 `rulebook/` |
| `docs/rules/` | 项目设计与裁定规范；保留已确认差异及明确标注的待审阅内容，不是正式规则集 |
| `rulebook/` | 基础条文正按汉晋差异逐项改编。[内容规则试稿](../../rulebook/index.md#内容规则试稿)含83个游戏牌条目，以及标准包及阵、势、变、权四包共142张武将牌、272个具名技能条目、4面君主大旗和20种翼从，尚未正式定稿 |
| 标准武将表 | 2026-11-13 按 `assets/docs/石激桑武将列表.json` 核对 90 张武将、19 条统领来源及 14 种翼从，校正编号、完整称号、珠联及技能原文；技能原文作为卡面资料保留，标准包规范描述已另编试稿 |

## 游戏流程术语

[移出游戏/移回游戏](../../rulebook/terms/game-flow-terms/remove-player.md)收录角色移出、移回及其后各时机的结算顺序。已同步多角色结算顺序原则、回合事件与【调虎离山】。词条以〖归安〗和〖率然〗举例，说明同时移出和逐目标移出时的发动次数及同时移回时的结算。

## 游戏牌

[游戏牌试稿](../../rulebook/content/cards/README.md)按正式牌表分列83个牌目，含7项基本牌、35项锦囊牌、41项装备牌。七张势力锦囊中六张为普通锦囊，一张为延时锦囊。“诏书”随势力锦囊说明，按特殊标记处理。各牌目列出基础牌位、替换关系和实体牌标记。已对照[牌位登记](../../pkg/ziqiao_cards/data/slots.lua)核对162个基础牌位、12张替换牌、14张君主装备、7张势力锦囊、35张应变牌及13处合纵标记（含替换牌）。编纂范围为规则集正文与引用，未修改玩家可见牌面或结算程序。

## 武将牌、君主大旗与翼从

[六势力标准包试稿](../../rulebook/index.md#内容规则试稿)已按[武将表](../rules/standard-generals.md)补齐35名武将的63个技能和5种翼从。现收录90名武将的159个天生技能条目、后天技能〖涉猎〗及14种翼从。编纂时按[书写规范](writing-guide.md#内容条文的取舍)区分操作的执行者与持牌者、可执行性与实际移牌结果。

[阵、势、变、权试稿](../../rulebook/index.md#阵势变权)在已有5张武将牌的基础上补齐其余47张，合计48张普通武将牌、4张君主武将牌、106个牌面技能和6个单列的后天技能。4面君主大旗随所属武将编排，[翼从](../../rulebook/content/retinues.md#八阵兵)新增6种。已按石激桑列表、完整旗牌面与逐将裁定核对，仍为试稿。

弩包单项试稿收录[杨奉&韩暹〖拔驾④〗](../../rulebook/content/generals/nu/han.md#han043)，只改写失去“舆”后的延时类效果，未计入整包统计。

### 六势力前十号武将

以下按最初编纂批次列出，跨包武将和翼从已计入上方各包汇总。另见[裁定记录](general-review.md)和[发动消耗复核](cost-review.md)。

- [魏势力前五将试稿](../../rulebook/content/generals/standard/wei.md)已按逐条裁定修订，卡面原文保留。
- [WEI006～010 试稿](../../rulebook/content/generals/standard/wei.md#wei006)收录五名武将的九个技能。
- [SHU001～010 试稿](../../rulebook/content/generals/standard/shu.md)收录十名武将的十五个技能及[周仓、白马义从、西凉精骑](../../rulebook/content/retinues.md#周仓)。[〖铁骑〗](../rules/generals/shu006-machao.md)与[〖涅槃〗](../rules/generals/shu010-pangtong.md)按逐将裁定编写。
- [HAN001～010 试稿](../../rulebook/content/generals/standard/han.md)含[权包刘宏](../../rulebook/content/generals/quan/han.md)及[穆顺](../../rulebook/content/retinues.md#穆顺)。
- [WU001～010 试稿](../../rulebook/content/generals/standard/wu.md)含[势包孙策](../../rulebook/content/generals/shi/wu.md)、后天技能〖涉猎〗及[锦帆军](../../rulebook/content/retinues.md#锦帆军)。
- [QUN001～010 试稿](../../rulebook/content/generals/standard/qun.md)含[势包董卓](../../rulebook/content/generals/shi/qun.md)、[变包左慈](../../rulebook/content/generals/bian/qun.md)、后天技能〖崩坏〗及[黄巾雷使](../../rulebook/content/retinues.md#黄巾雷使)。
- [JIN001～010 试稿](../../rulebook/content/generals/standard/jin.md)含[阵包杜预](../../rulebook/content/generals/zhen/jin.md)及[腹心死士](../../rulebook/content/retinues.md#腹心死士)。
