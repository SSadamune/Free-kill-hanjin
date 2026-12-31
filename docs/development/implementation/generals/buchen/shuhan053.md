# SHU&HAN053 许靖

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shuhan053`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-han053-xujing.md)

<a id="shuhan053-1"></a>

## 〖许名〗

使用结算结束后，沿指定路径摸牌的后续以武将技能优先级处理。原生回归通过转化的【远交近攻】验证指定路径上的角色实际摸牌。[不臣篇专项](../../../../../tests/buchen_middle.lua)

> 出牌阶段限一次，你可以将一张锦囊牌当【远交近攻】使用，然后令你与一个目标任意一条路径之间的所有角色各摸一张牌。

〖许名〗在将一张锦囊牌当【远交近攻】使用后，从该牌的目标中选择一名角色，再选择许靖与该目标之间的任意一条座次路径，令位于该路径之间的所有角色（不含许靖与该目标本身）各摸一张牌。目标唯一时直接采用，不再弹出选人框。 接线入口为 `viewas`、`fk.CardUseFinished`。 [ziqiao__skill_shuhan053_1](../../../../../pkg/ziqiao_buchen/skills/skill_shuhan053_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L123)。比较锦囊材料与【远交近攻】收益，沿两条路径计算沿途摸牌收益。

<a id="shuhan053-2"></a>

## 〖靖德〗

> 锁定技，当你受到伤害时，你明置自己或来源的一张武将牌，然后令此伤害-1。

〖靖德〗可以在许靖处于暗置状态时通过明置自身来触发，发动时选择的明置对象也可以是伤害来源的暗置武将牌。 接线入口为 `fk.DamageInflicted`。 [ziqiao__skill_shuhan053_2](../../../../../pkg/ziqiao_buchen/skills/skill_shuhan053_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。优先明置伤害来源，受限时从自身可明置位置选择。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-han053-xujing.md#验收场景)
