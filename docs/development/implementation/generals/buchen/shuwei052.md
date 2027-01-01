# SHU&WEI052 黄权

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shuwei052`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-wei052-huangquan.md)

<a id="shuwei052-1"></a>

## 〖谏疏〗

> 准备阶段，你可以卜算3，将其中一张牌置于武将牌上，称为“疏”，然后令一名与你势力相同的其他角色选择一项：1.用一个武将交换此武将；2.你变更此武将。

〖谏疏〗从本次卜算的三张牌中留下一张置于武将牌上作为“疏”；选择界面沿用卜算结果的两行布局，按置于牌堆顶、牌堆底的顺序分别显示，再从中选择一张。若场上有与黄权势力相同的其他角色，再由该同势力角色选择用一个武将交换此武将，或令黄权变更此武将。 接线入口为 `fk.EventPhaseStart`，选牌使用 `ziqiao_jianshu` Poxi 方法。 [ziqiao__skill_shuwei052_1](../../../../../pkg/ziqiao_buchen/skills/skill_shuwei052_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。复用卜算排列，选低留牌价值的「疏」和同势力角色，比较武将牌交换与变更。

<a id="shuwei052-2"></a>

## 〖忠勤〗

> 若“疏”的数量达到你的体力值，你可以将所有“疏”当国【无懈可击】使用。

〖忠勤〗须将武将牌上的所有“疏”合并当一张国【无懈可击】使用。 接线入口为 `viewas`。 [ziqiao__skill_shuwei052_2](../../../../../pkg/ziqiao_buchen/skills/skill_shuwei052_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-wei052-huangquan.md#验收场景)
