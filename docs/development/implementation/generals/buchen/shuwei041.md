# SHU&WEI041 夏侯霸

不臣篇普通武将。武将 ID 为 `qiao_heg__shuwei041`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-wei041-xiahouba.md)

<a id="shuwei041-1"></a>

## 〖豹烈〗

> 锁定技，出牌阶段开始时，你选择至少X名攻击范围内含有你且与你势力不同的角色（X为你的体力值，不足则全选），这些角色依次需对你使用一张【杀】，否则你弃置其一张牌；你对体力值大于等于你的角色使用【杀】无距离和次数限制。

〖豹烈〗在出牌阶段开始时收集所有攻击范围内含有夏侯霸且与夏侯霸势力不同的角色，夏侯霸的当前体力值决定了最低选择数量，人数不足时必须全选；被选中的角色依次选择对夏侯霸使用一张【杀】，或者被夏侯霸弃置一张牌。 接线入口为 `fk.EventPhaseStart`、`targetmod`。 [qiao__skill_shuwei041_1](../../../../../pkg/qiao_buchen/skills/skill_shuwei041_1.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-wei041-xiahouba.md#验收场景)
