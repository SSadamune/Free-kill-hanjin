# QUN&WU051 士燮

不臣篇普通武将。武将 ID 为 `ziqiao_heg__qunwu051`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-wu051-shixie.md)

<a id="qunwu051-1"></a>

## 〖避乱〗

> 锁定技，其他角色计算与你的距离+X（X为你装备区里的牌数）。

〖避乱〗只增加其他角色计算与士燮的距离，不影响士燮计算与其他角色的距离。 接线入口为 `distance`。 [ziqiao__skill_qunwu051_1](../../../../../pkg/ziqiao_buchen/skills/skill_qunwu051_1.lua)

<a id="qunwu051-2"></a>

## 〖礼下〗

> 其他势力角色的准备阶段，若你不在其攻击范围内，其可以弃置你装备区的一张牌，然后失去1点体力；若其不如此做，当前回合结束时，你可以与其各摸一张牌。

〖礼下〗不提供预亮。准备阶段只检查已公开且有效的来源。回合角色选择弃牌时，战报记录该角色发动士燮的〖礼下〗。未弃牌才登记本回合的摸牌机会。回合末先消费记录，再询问士燮是否各摸一张，不再进入发动、亮将和战报流程。[原生回归](../../../../../tests/buchen_upper.lua)覆盖暗置、先明后暗、弃牌和移出分支。绕过发动流程后仍显式检查士燮是否移出，移回前不询问。 [ziqiao__skill_qunwu051_2](../../../../../pkg/ziqiao_buchen/skills/skill_qunwu051_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-wu051-shixie.md#验收场景)
