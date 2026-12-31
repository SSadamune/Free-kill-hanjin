# WEI&JIN053 王基

不臣篇普通武将。武将 ID 为 `ziqiao_heg__weijin053`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-jin053-wangji.md)

<a id="weijin053-1"></a>

## 〖奇制〗

> 每回合限一次，当你使用基本牌或锦囊牌指定目标后，你可以弃置一名不为此牌目标的角色一张牌，然后其摸一张牌。

〖奇制〗在王基使用基本牌或锦囊牌第一次指定目标后触发，由王基选择一名不在这张牌目标中的角色，弃置其一张牌，再由该角色摸一张牌。 接线入口为 `fk.TargetSpecified`。 [ziqiao__skill_weijin053_1](../../../../../pkg/ziqiao_buchen/skills/skill_weijin053_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。比较弃牌与补牌后果，区分自弃和选择其他角色的牌。

<a id="weijin053-2"></a>

## 〖进趋〗

> 准备阶段，你可以摸两张牌，然后弃置手牌至至多为体力上限，令本回合“奇制”可发动次数和你的手牌上限+X（X为以此法弃牌数）。

〖进趋〗在准备阶段先摸两张牌，再将手牌弃置至至多为体力上限，并根据实际弃置的牌数同时提高本回合〖奇制〗的可发动次数以及王基的手牌上限。 接线入口为 `fk.EventPhaseStart`、`maxcards`。 [ziqiao__skill_weijin053_2](../../../../../pkg/ziqiao_buchen/skills/skill_weijin053_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。发动摸牌，区分必弃数量和可选的额外弃牌。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-jin053-wangji.md#验收场景)

- [JinquHandLimitAndExtraQizhiQuota](../../../../../tests/buchen_upper.lua#L40)
