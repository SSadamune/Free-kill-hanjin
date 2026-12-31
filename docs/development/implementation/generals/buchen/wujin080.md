# WU&JIN080 吾彦

不臣篇普通武将。武将 ID 为 `ziqiao_heg__wujin080`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wu-jin080-wuyan.md)

<a id="wujin080-1"></a>

## 〖屏江〗

> 与你势力相同的角色受到伤害时，你可以弃置一张牌并令其横置，然后防止此伤害。

〖屏江〗要求能够实际令受伤的同势力角色从“未横置”变为“横置”状态，才可以弃置一张牌并防止此伤害。 吾彦弃【固国安邦】时，即使该牌改为移出游戏也已支付消耗。成功横置后防止伤害。吴势力的吾彦也可用一张“薪”支付。[消耗通则](../../../../rules/general-principles.md) · [原生回归](../../../../../tests/fa_lords_wqj.lua)。接线入口为 `fk.DamageInflicted`。 [ziqiao__skill_wujin080_1](../../../../../pkg/ziqiao_buchen/skills/skill_wujin080_1.lua)

<a id="wujin080-2"></a>

## 〖回澜〗

> 限定技，出牌阶段，你可以重置一名与你势力相同的角色，然后其视为使用一张【杀】，若造成伤害，你可以重复此流程（不能再选择相同角色）并令以此法再使用的【杀】伤害+1。

〖回澜〗每次发动都必须实际重置一名此前未选过的同势力角色；只有前一张视为使用的【杀】造成伤害后，才允许继续重复此流程，且每重复一次，下一张视为使用的【杀】伤害再加一。 接线入口为 `active`。 [ziqiao__skill_wujin080_2](../../../../../pkg/ziqiao_buchen/skills/skill_wujin080_2.lua)

## 验证

- 机器人从原生活动回包发动〖回澜〗。被重置的队友在自己的虚拟【杀】请求中选中敌人并造成伤害。[机器人原生用例](../../../../../tests/robot_ai.lua)

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wu-jin080-wuyan.md#验收场景)

- [PingjiangRequiresActualChainTransition](../../../../../tests/buchen_upper.lua#L63)
