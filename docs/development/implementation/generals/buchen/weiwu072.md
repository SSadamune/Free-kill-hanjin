# WEI&WU072 唐咨

不臣篇普通武将。武将 ID 为 `ziqiao_heg__weiwu072`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-wu072-tangzi.md)

<a id="weiwu072-1"></a>

## 〖浮海〗

> 当你受到伤害后，或使用装备牌后，你可以将一名角色场上的一张牌移动给其相邻的角色。

〖浮海〗可以在唐咨受到伤害后或使用装备牌后发动。 接线入口为 `fk.Damaged`、`fk.CardUseFinished`。 [ziqiao__skill_weiwu072_1](../../../../../pkg/ziqiao_buchen/skills/skill_weiwu072_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。比较相邻角色间可移动的装备与判定牌，分步选来源、牌和接收者。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-wu072-tangzi.md#验收场景)

- [FuhaiMovesEquipmentOnlyToVacantAdjacentSeat](../../../../../tests/buchen_upper.lua#L178)
