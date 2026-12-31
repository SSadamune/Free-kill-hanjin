# AM(QUN&HAN068) 刘焉

不臣篇专属野心家。武将 ID 为 `ziqiao_heg__am_qunhan068`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/am-qun-han068-liuyan.md)

<a id="am-qunhan068-1"></a>

## 〖监牧〗

> 每回合限一次，当你使用牌指定目标时，你可以选择一项：1.多指定任意名距离1的角色为目标（须符合使用条件）；2.取消任意名距离1的目标，然后获得被取消的目标各一张牌。

〖监牧〗的时机写为“指定目标时”，但实际上位于规则集的“选择目标后”。 接线入口为 `fk.AfterCardTargetDeclared`。 [ziqiao__skill_am_qunhan068_1](../../../../../pkg/ziqiao_buchen/skills/skill_am_qunhan068_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L587)。按距离与当前合法目标比较增加或取消目标，计入取得牌的收益，并为需要子目标的牌选择合法组合。

<a id="am-qunhan068-2"></a>

## 〖图射〗

> 当你于出牌阶段使用第X张牌指定目标后，你可以摸X张牌（X为此牌的目标角色数）。

〖图射〗只在这次用牌的第一次“指定目标后”检查一次；如果当前用牌序号与此时的目标角色数相等，刘焉就可以摸等量的牌，同一次用牌不会再次提供发动机会。 接线入口为 `fk.TargetSpecified`。 [ziqiao__skill_am_qunhan068_2](../../../../../pkg/ziqiao_buchen/skills/skill_am_qunhan068_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。在能获得摸牌收益时接受技能。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/am-qun-han068-liuyan.md#验收场景)
