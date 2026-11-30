# SHU&HAN077 孙狼

不臣篇普通武将。武将 ID 为 `qiao_heg__shuhan077`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-han077-sunlang.md)

<a id="shuhan077-1"></a>

## 〖拒役〗

> 当你或体力值为1的其他角色成为伤害锦囊牌的目标时，你可以取消之并选择一项：1.对使用者使用一张【杀】；2.失去1点体力。

〖拒役〗会对伤害锦囊牌的目标逐个检查是否符合条件（孙狼自身或体力值为 1 的其他角色）；取消其中一名目标后，孙狼须选择对该锦囊牌的使用者使用一张【杀】，或者自己失去 1 点体力。 接线入口为 `fk.TargetConfirming`。 [qiao__skill_shuhan077_1](../../../../../pkg/qiao_buchen/skills/skill_shuhan077_1.lua)

<a id="shuhan077-2"></a>

## 〖应绶〗

> 锁定技，若你处于阵法，则阵法内与你势力相同的角色每回合使用首张【杀】时摸一张牌；否则你的红桃锦囊牌只能当【杀】使用。

〖应绶〗在孙狼处于阵法内时，按阵法内每名同势力角色分别计算其每回合使用的首张【杀】；若孙狼不处于阵法内，则触发后半段效果，限制孙狼的红桃锦囊牌只能当【杀】使用。 接线入口为 `fk.CardUsing`。 [qiao__skill_shuhan077_2](../../../../../pkg/qiao_buchen/skills/skill_shuhan077_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-han077-sunlang.md#验收场景)
