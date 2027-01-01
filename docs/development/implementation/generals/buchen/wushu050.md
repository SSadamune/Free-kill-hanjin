# WU&SHU050 潘濬

不臣篇普通武将。武将 ID 为 `ziqiao_heg__wushu050`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wu-shu050-panjun.md)

<a id="wushu050-1"></a>

## 〖观微〗

> 每回合限一次，一名角色出牌阶段结束时，若其此阶段使用牌数大于1且花色均相同，你可以弃置一张牌并令其执行额外的摸牌或出牌阶段（若你弃置牌也为此花色，则两阶段均执行）。

〖观微〗逐一核对当前角色在同一出牌阶段内使用过的所有牌，要求至少使用两张牌且这些牌的花色均相同；潘濬弃置一张牌后令其执行额外阶段，如果潘濬弃置的牌也与该花色相同，则令其依次执行额外的摸牌阶段和出牌阶段。 接线入口为 `fk.EventPhaseEnd`。 [ziqiao__skill_wushu050_1](../../../../../pkg/ziqiao_buchen/skills/skill_wushu050_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。按本阶段用牌花色比较获得两个阶段与单个阶段的收益，另选额外阶段。

<a id="wushu050-2"></a>

## 〖公清〗

> 锁定技，当你造成的伤害被防止或减少前，无视之。

〖公清〗无视任何企图防止或减少潘濬所造成伤害的效果。 接线入口为 `fk.PreDamage`。 [ziqiao__skill_wushu050_2](../../../../../pkg/ziqiao_buchen/skills/skill_wushu050_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wu-shu050-panjun.md#验收场景)

- [GongqingIgnoresZhongjueButPaysDiscard](../../../../../tests/buchen_lower.lua#L87)
