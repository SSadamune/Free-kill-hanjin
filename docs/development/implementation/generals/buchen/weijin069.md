# WEI&JIN069 鲁芝

不臣篇普通武将。武将 ID 为 `ziqiao_heg__weijin069`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-jin069-luzhi.md)

<a id="weijin069-1"></a>

## 〖卫境〗

> 轮次技，当你需要使用【杀】或【闪】时，若你有手牌，你可以视为使用之。

〖卫境〗在鲁芝有手牌时可视为使用【杀】或【闪】，发动时不需要消耗手牌；使用【杀】与使用【闪】共享每轮限一次的额度。服务端重建求闪/求杀回复时，请求 pattern 已清除，优先信任交互框回传的杀/闪牌名；仅在 pattern 仍存在时按请求过滤，避免把闪重写成杀导致无事发生。 接线入口为 `viewas`。 [ziqiao__skill_weijin069_1](../../../../../pkg/ziqiao_buchen/skills/skill_weijin069_1.lua)

<a id="weijin069-2"></a>

## 〖清忠〗

> 出牌阶段开始时，你可以摸两张牌，然后此阶段结束时，你选择一名手牌最少的角色，你与其交换手牌。

〖清忠〗在出牌阶段开始时决定是否摸两张牌，到该出牌阶段结束时才比较场上各角色当时的手牌数并选择交换手牌的对象。 接线入口为 `fk.EventPhaseStart`、`fk.EventPhaseEnd`。 [ziqiao__skill_weijin069_2](../../../../../pkg/ziqiao_buchen/skills/skill_weijin069_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。按最低手牌数估计交换损失，出牌阶段结束后重新比较交换对象。

## 验证

- 机器人比较本轮攻防共用额度，当前能用【闪】避免濒死时优先使用。原生回归覆盖同轮第二次求【闪】时额度已用掉、出牌阶段保留额度、为致命【杀】花掉原本可留给稍后出牌的额度，以及【万箭齐发】要求打出【闪】时无法用〖卫境〗代替。[原生用例](../../../../../tests/robot_ai.lua) · [攻防取舍](../../../../../tests/robot_limited_trigger.lua)

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-jin069-luzhi.md#验收场景)

- [QingzhongChoosesSelfAmongTiedMinimum](../../../../../tests/buchen_middle.lua#L37)
