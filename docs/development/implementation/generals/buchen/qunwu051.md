# QUN&WU051 士燮

不臣篇普通武将。武将 ID 为 `ziqiao_heg__qunwu051`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-wu051-shixie.md)

<a id="qunwu051-1"></a>

## 〖避乱〗

> 锁定技，其他角色计算与你的距离+X（X为你装备区里的牌数）。

〖避乱〗只增加其他角色计算与士燮的距离，不影响士燮计算与其他角色的距离。 接线入口为 `distance`。 [ziqiao__skill_qunwu051_1](../../../../../pkg/ziqiao_buchen/skills/skill_qunwu051_1.lua)

<a id="qunwu051-2"></a>

## 〖礼下〗

> 其他势力角色的准备阶段，若你不在其攻击范围内，其可以弃置你装备区的一张牌，然后失去1点体力；若其不如此做，当前回合结束时，你可以与其各摸一张牌。

〖礼下〗的发动权在回合角色。 接线入口为 `fk.EventPhaseStart`、`fk.TurnEnd`。 [ziqiao__skill_qunwu051_2](../../../../../pkg/ziqiao_buchen/skills/skill_qunwu051_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-wu051-shixie.md#验收场景)
