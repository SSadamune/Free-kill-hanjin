# HAN&WEI032 卫兹

不臣篇普通武将。武将 ID 为 `ziqiao_heg__hanwei032`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/han-wei032-weizi.md)

<a id="hanwei032-1"></a>

## 〖兴武〗

> 限定技，其他角色的准备阶段，你可以交给其所有手牌，然后其于本回合每次造成伤害后，若你的手牌数小于势力数，你摸两张牌。

机器人比较整手交付成本，以及受牌队友随后可能造成的伤害和补牌收益。[机器人决策](../../robot-ai.md#逐技能策略总表)

发动〖兴武〗将所有手牌交给一名其他角色后，持续跟踪该受牌角色在本回合内造成的每一次伤害；每次造成伤害后，都实时比较卫兹当时的手牌数与场上势力数，如果手牌数小于势力数，卫兹便摸两张牌。 接线入口为 `fk.EventPhaseStart`、`fk.Damage`。 [ziqiao__skill_hanwei032_1](../../../../../pkg/ziqiao_buchen/skills/skill_hanwei032_1.lua)

<a id="hanwei032-2"></a>

## 〖烈节〗

> 当你受到伤害后，你可以弃置至多两张牌，摸等量的牌并令来源选择一项：1.你摸X张牌；2.弃置X张牌（X为你弃置的红色牌数）。

发动〖烈节〗时，卫兹先弃置至多两张牌并摸等量的牌，再统计此次实际弃置的红色牌张数 X，令伤害来源选择一项：让卫兹再摸 X 张牌，或者由伤害来源自己弃置 X 张牌。 接线入口为 `fk.Damaged`。 [ziqiao__skill_hanwei032_2](../../../../../pkg/ziqiao_buchen/skills/skill_hanwei032_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L527)。受伤者按牌色、留牌价值和可用回复选牌，优先利用低价值红牌。伤害来源按摸牌与自弃代价决定回应。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/han-wei032-weizi.md#验收场景)

- [XingwuChecksKingdomsOnEachDamage](../../../../../tests/buchen_upper.lua#L23)
