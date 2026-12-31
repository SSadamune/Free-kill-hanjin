# AM(JIN039) 司马伦

不臣篇专属野心家。武将 ID 为 `ziqiao_heg__am_jin039`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/am-jin039-simalun.md)

<a id="am-jin039-1"></a>

## 〖巫惑〗

> 每回合限一次，当你需要使用任意一种基本牌或普通锦囊牌时，你可以声明之并判定，若结果符合你的声明或你没有此花色的“巫”，将此牌置于武将牌上，称为“巫”，然后你视为使用声明的牌。

发动〖巫惑〗时，司马伦先声明一张所需的基本牌或普通锦囊牌，再进行判定。 接线入口为 `viewas`。 [ziqiao__skill_am_jin039_1](../../../../../pkg/ziqiao_buchen/skills/skill_am_jin039_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L103)。按已积累的「巫」花色估算判定成功机会，比较声明牌名与目标。

<a id="am-jin039-2"></a>

## 〖隳伦〗

> 锁定技，一轮开始时，若“巫”达到四张，你将所有“巫”交给其他角色，然后未因此获得牌的其他角色本轮使用【杀】对其距离1的角色伤害+1。

〖隳伦〗在一轮开始时检查“巫”的数量；如果达到四张，司马伦将所有“巫”分配交给其他角色，分配完毕后，未通过此次分配获得牌的其他角色，在本轮内使用【杀】对距离为 1 的角色造成的伤害 +1。 接线入口为 `fk.RoundStart`、`fk.DamageCaused`。 [ziqiao__skill_am_jin039_2](../../../../../pkg/ziqiao_buchen/skills/skill_am_jin039_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L188)。逐张分配「巫」，兼顾受牌收益和未获牌者对低体力友方的加伤风险。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/am-jin039-simalun.md#验收场景)
