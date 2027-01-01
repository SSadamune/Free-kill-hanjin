# 纵横捭阖

| 编号 | 武将 | 技能 |
| --- | --- | --- |
| HAN027 | [臧洪](zongheng/han027.md) | [烈誓](zongheng/han027.md#han027-1)、[穷竭](zongheng/han027.md#han027-2)；纵横技能卡 [烈誓·纵横](zongheng/han027.md#han027-1-zongheng) |
| HAN045 | [段煨](zongheng/han045.md) | [垦屯](zongheng/han045.md#han045-1)、[巡狩](zongheng/han045.md#han045-2) |
| WEI058 | [王朗](zongheng/wei058.md) | [鼓舌](zongheng/wei058.md#wei058-1)、[激词](zongheng/wei058.md#wei058-2)；纵横技能卡 [鼓舌·纵横](zongheng/wei058.md#wei058-1-zongheng) |
| WEI084 | [华歆](zongheng/wei084.md) | [望归](zongheng/wei084.md#wei084-1) |
| SHU074 | [邓芝](zongheng/shu074.md) | [简亮](zongheng/shu074.md#shu074-1)、[危盟](zongheng/shu074.md#shu074-2)；纵横技能卡 [危盟·纵横](zongheng/shu074.md#shu074-2-zongheng) |
| SHU078 | [宗预](zongheng/shu078.md) | [气傲](zongheng/shu078.md#shu078-1)、[御严](zongheng/shu078.md#shu078-2) |
| WU018 | [诸葛瑾](zongheng/wu018.md) | [弘缓](zongheng/wu018.md#wu018-1)、[敦睦](zongheng/wu018.md#wu018-2)、[明哲](zongheng/wu018.md#wu018-3) |
| WU089 | [冯熙](zongheng/wu089.md) | [玉碎](zongheng/wu089.md#wu089-1)、[驳言](zongheng/wu089.md#wu089-2)；纵横技能卡 [驳言·纵横](zongheng/wu089.md#wu089-2-zongheng) |
| QUN060 | [祢衡](zongheng/qun060.md) | [狂才](zongheng/qun060.md#qun060-1)、[舌剑](zongheng/qun060.md#qun060-2) |
| QUN078 | [荀谌](zongheng/qun078.md) | [锋略](zongheng/qun078.md#qun078-1)、[暗涌](zongheng/qun078.md#qun078-2)；纵横技能卡 [锋略·纵横](zongheng/qun078.md#qun078-1-zongheng) |
| JIN042 | [王衍](zongheng/jin042.md) | [雌黄](zongheng/jin042.md#jin042-1)、[三窟](zongheng/jin042.md#jin042-2)；纵横技能卡 [雌黄·纵横](zongheng/jin042.md#jin042-1-zongheng) |
| JIN045 | [周旨](zongheng/jin045.md) | [计战](zongheng/jin045.md#jin045-1)、[飞渡](zongheng/jin045.md#jin045-2) |

六张纵横技能卡共用[授予入口](../../../../pkg/ziqiao_zongheng/manoeuvre.lua)与[回合清理](../../../../pkg/ziqiao_zongheng/skills/zongheng_rule.lua)。卡面及逐将裁定见[纵横捭阖开发稿](../../../rules/zongheng-generals.md)。

原生用例通过技能回包、拼点、判定、移牌和伤害事件验证结算；需要复现特定选择时，预设请求回复。真人客户端与联网联测进度见[开发状态](../../status.md#当前验收基线)。

机器人在出牌阶段评估六项原版技能及其纵横版，以及〖计战〗的两种转化。拼点、交牌、可选纵横授予、改判和各触发效果沿实际请求继续决策。[策略与原生验证](../robot-ai.md#纵横捭阖的策略覆盖)
