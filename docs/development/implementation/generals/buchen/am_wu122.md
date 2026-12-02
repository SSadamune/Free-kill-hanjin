# AM(WU122) 孙綝

不臣篇专属野心家。武将 ID 为 `qiao_heg__am_wu122`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/am-wu122-sunchen.md)

<a id="am-wu122-1"></a>

## 〖嗜戮〗

> 出牌阶段各限一次，你可以：1.额外变更副将并将原有副将和剩余备选武将置于武将牌上，称为“戮”，移去至每势力至多各一张；2.弃置所有手牌，摸等同“戮”所含势力数的牌。

〖嗜戮〗的两项效果在每个出牌阶段各限发动一次。 接线入口为 `active`。 [qiao__skill_am_wu122_1](../../../../../pkg/qiao_buchen/skills/skill_am_wu122_1.lua)

<a id="am-wu122-2"></a>

## 〖凶虐〗

> 锁定技，你和“戮”所含势力角色因【杀】对彼此造成伤害时，此伤害+1；“戮”所含势力角色不因【杀】对你造成伤害时，此伤害-1。

〖凶虐〗分为两部分判定：其一是孙綝与“戮”所含势力的角色因【杀】对彼此造成的伤害均 +1，其二是“戮”所含势力的角色不因【杀】对孙綝造成的伤害 -1。 接线入口为 `fk.DamageCaused`、`fk.DamageInflicted`。 [qiao__skill_am_wu122_2](../../../../../pkg/qiao_buchen/skills/skill_am_wu122_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/am-wu122-sunchen.md#验收场景)
