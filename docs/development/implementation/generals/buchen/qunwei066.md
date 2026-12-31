# QUN&WEI066 许攸

不臣篇普通武将。武将 ID 为 `ziqiao_heg__qunwei066`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-wei066-xuyou.md)

<a id="qunwei066-1"></a>

## 〖恃才〗

> 锁定技，当你受到伤害后，若伤害值：为1，你摸两张牌；大于1，你弃置所有手牌。

〖恃才〗根据单次伤害的实际伤害值来决定执行摸两张牌还是弃置所有手牌。 接线入口为 `fk.Damaged`。 [ziqiao__skill_qunwei066_1](../../../../../pkg/ziqiao_buchen/skills/skill_qunwei066_1.lua)

<a id="qunwei066-2"></a>

## 〖成略〗

> 每回合限一次，与你势力相同的角色使用多目标的牌后，你可以令其摸一张牌，然后若你受到过此牌的伤害，你可以令一名与你势力相同的角色获得一枚阴阳鱼标记。

〖成略〗在与许攸势力相同的角色使用多目标牌结束后，先令该角色摸一张牌；只有许攸实际受到过这张牌造成的伤害时，才可以再令一名同势力角色获得一枚阴阳鱼标记。 接线入口为 `fk.CardUseFinished`。 [ziqiao__skill_qunwei066_2](../../../../../pkg/ziqiao_buchen/skills/skill_qunwei066_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。接受同势力摸牌，按阴阳鱼价值与手牌数选择标记受益者。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-wei066-xuyou.md#验收场景)

- [ShicaiTreatsTwoSeparateHitsIndependently](../../../../../tests/buchen_generals.lua#L109)
