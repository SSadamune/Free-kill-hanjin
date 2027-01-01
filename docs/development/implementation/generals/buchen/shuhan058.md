# SHU&HAN058 张世平&苏双

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shuhan058`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-han058-zhangshiping-sushuang.md)

<a id="shuhan058-1"></a>

## 〖赀累〗

> 与你势力相同的角色准备和结束阶段，其可以将一至两张牌置于你武将牌上，称为“赀”，然后其可以获得另一张“赀”。若“赀”包含三种类别，与你势力相同的角色拥有“飞影”。

〖赀累〗使与张世平&苏双势力相同的角色在各自的准备阶段和结束阶段都拥有寄存“赀”的机会；存入一至两张牌后，可以选择获得另一张此前存放的“赀”，存入两张并换回一张也是允许的。 接线入口为 `fk.EventPhaseStart`。 [ziqiao__skill_shuhan058_1](../../../../../pkg/ziqiao_buchen/skills/skill_shuhan058_1.lua)

<a id="shuhan058-2"></a>

## 〖易械〗

> 出牌阶段限一次，你可以将一张“赀”交给一名其他角色，然后获得其装备区的一张牌。

〖易械〗交出的是武将牌上已有的一张“赀”，随后从接收该牌的其他角色的装备区里获得一张牌。 接线入口为 `active`。 [ziqiao__skill_shuhan058_2](../../../../../pkg/ziqiao_buchen/skills/skill_shuhan058_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-han058-zhangshiping-sushuang.md#验收场景)

- [ZileiThreeTypesGrantAndWithdrawRealFeiying](../../../../../tests/buchen_upper.lua#L164)
