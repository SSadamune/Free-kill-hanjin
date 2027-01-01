# JIN&WEI003 司马昭

不臣篇效忠版。武将 ID 为 `ziqiao_heg__jinwei003`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-wei003-simazhao.md)

<a id="jinwei003-1"></a>

## 〖昭然〗

> 出牌阶段开始时，你可以令此阶段内你的手牌对所有角色可见，且你首次失去每种花色最后的手牌后，摸一张牌或弃置其他角色一张牌。

〖昭然〗开启后，司马昭的手牌在该出牌阶段内会持续对所有角色可见，且每种花色只在该阶段首次失去最后一张手牌时触发结算。 接线入口为 `fk.EventPhaseStart`、`visibility`、`fk.AfterCardsMove`。 [ziqiao__skill_jin003_1](../../../../../pkg/ziqiao_generals/skills/skill_jin003_1.lua)

<a id="jinwei003-2"></a>

## 〖挟征〗

> 限定技，出牌阶段，你可以令一名角色需将一张基本牌当【杀】对你指定的角色使用，否则你获得其所有手牌，交给其等同其体力值的牌。

〖挟征〗要求被选择的角色将一张基本牌当【杀】对司马昭指定的角色使用；只有对方未按要求使用时，司马昭才获得其所有手牌，并再交给其等同于其体力值数量的牌。 接线入口为 `active`。 [ziqiao__skill_jin003_2](../../../../../pkg/ziqiao_generals/skills/skill_jin003_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-wei003-simazhao.md#验收场景)
