# HAN&WEI031 鲍信

不臣篇普通武将。武将 ID 为 `ziqiao_heg__hanwei031`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/han-wei031-baoxin.md)

<a id="hanwei031-1"></a>

## 〖血路〗

> 锁定技，当你于回合内使用锦囊牌后，你弃置一张牌并令你本回合使用【杀】的次数+1，若此牌为红色基本牌，你摸一张牌；结束阶段，你弃置一名其他角色至多X张牌（X为你本回合剩余【杀】次数）。

鲍信在自己的回合使用锦囊牌后，〖血路〗要求他弃置一张牌，随后本回合使用【杀】的次数上限 +1。 接线入口为 `fk.CardUseFinished`、`targetmod`、`fk.EventPhaseStart`。 [ziqiao__skill_hanwei031_1](../../../../../pkg/ziqiao_buchen/skills/skill_hanwei031_1.lua)

上限增益进入[出杀次数标签](../../skill-ui.md#出杀次数)。独立「血路」标签保留结束阶段的弃牌效果，并于结束阶段显示当前可弃张数。

[机器人策略](../../robot-ai.md#逐技能策略总表)。将弃红色基本牌的补牌计入费用，按剩余次数与目标牌数拆牌。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/han-wei031-baoxin.md#验收场景)

- [XueluConsumesDiscardBeforeIncreasingSlashQuota](../../../../../tests/buchen_lower.lua#L52)
