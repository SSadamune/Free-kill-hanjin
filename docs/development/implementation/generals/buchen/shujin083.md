# SHU&JIN083 谯周

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shujin083`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-jin083-qiaozhou.md)

<a id="shujin083-1"></a>

## 〖汇命〗

> 轮次技，已确定势力角色的准备阶段，你可以卜算4，你展示因此置于牌堆底的卜算牌，其可以受到1点无来源伤害并获得其中的伤害牌。

〖汇命〗要求当前回合角色已确定势力。 接线入口为 `fk.EventPhaseStart`。 [ziqiao__skill_shujin083_1](../../../../../pkg/ziqiao_buchen/skills/skill_shujin083_1.lua)

<a id="shujin083-2"></a>

## 〖寄国〗

> 限定技，当一名角色死亡后，你可以令所有与你势力相同的角色各回复1点体力，且各交给来源一张牌。

机器人合计己方可回复的体力与各自向伤害来源交牌的成本。[机器人决策](../../robot-ai.md#逐技能策略总表)

〖寄国〗在一名角色死亡后触发，令所有与谯周势力相同的角色各回复 1 点体力，并各交给造成该角色死亡的伤害来源一张牌。 接线入口为 `fk.Deathed`。 [ziqiao__skill_shujin083_2](../../../../../pkg/ziqiao_buchen/skills/skill_shujin083_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-jin083-qiaozhou.md#验收场景)

- [HuimingOnlyOffersDamageWhenBottomContainsDamageCards](../../../../../tests/buchen_upper.lua#L109)
