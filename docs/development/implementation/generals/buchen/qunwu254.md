# QUN&WU254 祖郎

不臣篇普通武将。武将 ID 为 `ziqiao_heg__qunwu254`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-wu254-zulang.md)

<a id="qunwu254-1"></a>

## 〖扰袭〗

> 每轮限两次，其他角色的结束阶段，若你未于本回合内失去过牌，你可以视为对其使用一张【杀】。

〖扰袭〗检查祖郎在本回合内是否未失去过牌，每轮最多可发动两次。 接线入口为 `fk.EventPhaseStart`。 [ziqiao__skill_qunwu254_1](../../../../../pkg/ziqiao_buchen/skills/skill_qunwu254_1.lua)

机器人按本轮剩余次数比较对当前敌人使用【杀】和等待之后敌人结束阶段的收益。原生回归覆盖尚有两次时发动、只剩一次时为濒死目标保留机会。[机器人策略与回归](../../robot-ai.md#限定技与轮次技的机会成本) · [原生用例](../../../../../tests/robot_limited_trigger.lua)

<a id="qunwu254-2"></a>

## 〖恃力〗

> 其他角色出牌阶段限一次，其可以与你拼点：若你赢，你摸一张牌；若你没赢，你暗置此武将牌。

〖恃力〗由处于出牌阶段的其他角色发起拼点：若祖郎拼点获胜，则祖郎摸一张牌；若祖郎拼点输或平点（即没赢），则暗置祖郎这张武将牌。  [ziqiao__skill_qunwu254_2](../../../../../pkg/ziqiao_buchen/skills/skill_qunwu254_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-wu254-zulang.md#验收场景)
