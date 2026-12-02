# JIN&WU055 陶璜

不臣篇普通武将。武将 ID 为 `qiao_heg__jinwu055`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-wu055-taohuang.md)

<a id="jinwu055-1"></a>

## 〖赂遗〗

> 出牌阶段限一次，你可以展示一张非基本牌，令两名角色拼点：赢的角色获得展示牌。

〖赂遗〗展示的非基本牌独立于双方用来拼点的两张牌，只有拼点获胜的角色才能获得这张展示牌。 接线入口为 `active`。 [qiao__skill_jinwu055_1](../../../../../pkg/qiao_buchen/skills/skill_jinwu055_1.lua)

<a id="jinwu055-2"></a>

## 〖破伏〗

> 你可以将一张【闪】当【无懈可击】、【无懈可击】当【闪】使用，若目标牌以你为唯一目标，你获得之或对当前回合角色造成1点伤害。

〖破伏〗允许将【闪】和【无懈可击】互相转化使用，使用后须检查被响应的目标牌是否仅以陶璜为唯一目标，满足条件时才可以选择获得该目标牌或对当前回合角色造成 1 点伤害。 接线入口为 `viewas`、`fk.CardUseFinished`。 [qiao__skill_jinwu055_2](../../../../../pkg/qiao_buchen/skills/skill_jinwu055_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-wu055-taohuang.md#验收场景)
