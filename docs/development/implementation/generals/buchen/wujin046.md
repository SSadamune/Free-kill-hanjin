# WU&JIN046 周处

不臣篇普通武将。武将 ID 为 `ziqiao_heg__wujin046`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wu-jin046-zhouchu.md)

<a id="wujin046-1"></a>

## 〖除害〗

> 你可以将两张牌当【决斗】对两个目标使用，然后若此牌对所有目标均造成了伤害，你获得“谋断”（已有则改为摸两张牌），本回合此技能失效。

只有满足条件时，周处才获得〖谋断〗并令〖除害〗本回合失效；若周处已经拥有〖谋断〗，则获得技能的部分改为摸两张牌。 接线入口为 `active`。 [ziqiao__skill_wujin046_1](../../../../../pkg/ziqiao_buchen/skills/skill_wujin046_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L641)。选择两张材料和两名【决斗】目标，按各自受伤概率估算额外获得〖谋断〗或摸两张牌的收益。

## 统领与翼从

周处使用【杀】提供【无难军】。[翼从技能入口](../../../../../pkg/ziqiao_buchen/skills/retinue_skill_wunan_jun.lua) · [统领费用与选择](../../../../rules/commander-retinue.md)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wu-jin046-zhouchu.md#验收场景)

- [WunanCostsAtLeastTwoAndOnlyOnce](../../../../../tests/buchen_middle.lua#L76)
- 机器人回归使用同席的两个【无难军】实例。第一次支付两张牌封锁【闪】，第二次询问保留剩余牌，实际伤害命中。[机器人原生用例](../../../../../tests/robot_ai.lua)
