# JIN&WU055 陶璜

不臣篇普通武将。武将 ID 为 `ziqiao_heg__jinwu055`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-wu055-taohuang.md)

<a id="jinwu055-1"></a>

## 〖赂遗〗

> 出牌阶段限一次，你可以展示一张非基本牌，令两名角色拼点：赢的角色获得展示牌。

〖赂遗〗展示的非基本牌独立于双方用来拼点的两张牌，只有拼点获胜的角色才能获得这张展示牌。 接线入口为 `active`。 [ziqiao__skill_jinwu055_1](../../../../../pkg/ziqiao_buchen/skills/skill_jinwu055_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L457)。比较展示非基本牌的收益与各组拼点角色。自己参赛时从剩余手牌预选拼点牌，保留有利点数。

<a id="jinwu055-2"></a>

## 〖破伏〗

> 你可以将一张【闪】当【无懈可击】、【无懈可击】当【闪】使用，若目标牌以你为唯一目标，你获得之或对当前回合角色造成1点伤害。

〖破伏〗允许将【闪】和【无懈可击】互相转化使用，使用后须检查被响应的目标牌是否仅以陶璜为唯一目标，满足条件时才可以选择获得该目标牌或对当前回合角色造成 1 点伤害。无可获得的牌且没有存活的当前回合角色时，不触发后续选项。 接线入口为 `viewas`、`fk.CardUseFinished`。 [ziqiao__skill_jinwu055_2](../../../../../pkg/ziqiao_buchen/skills/skill_jinwu055_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L514)。【闪】与【无懈可击】互转时计入唯一目标的后续收益，结算时再比较获得牌与对使用者造成伤害。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-wu055-taohuang.md#验收场景)
