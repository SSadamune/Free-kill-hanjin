# WEI&QUN112 蔡瑁&张允

不臣篇普通武将。武将 ID 为 `qiao_heg__weiqun112`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-qun112-caimao-zhangyun.md)

<a id="weiqun112-1"></a>

## 〖逐流〗

> 锁定技，你的回合内，当你连续使用：两张伤害牌时，你回复1点体力；三张非伤害且非回复牌时，你失去1点体力。然后重置此计次。

〖逐流〗在蔡瑁&张允自己的回合内统计连续用牌。 接线入口为 `fk.CardUsing`。 [qiao__skill_weiqun112_1](../../../../../pkg/qiao_buchen/skills/skill_weiqun112_1.lua)

<a id="weiqun112-2"></a>

## 〖叠浪〗

> 锁定技，当你使用【杀】对其他角色造成伤害时，若其体力值与你相同，此伤害+1。

〖叠浪〗在造成伤害时比较受伤角色与蔡瑁&张允的当前体力值，适用范围包括属性【杀】引发的连环传导伤害。 接线入口为 `fk.DamageCaused`。 [qiao__skill_weiqun112_2](../../../../../pkg/qiao_buchen/skills/skill_weiqun112_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-qun112-caimao-zhangyun.md#验收场景)

- [ZhuliuRestartsAfterEachPairAndRecoveryCard](../../../../../tests/buchen_generals.lua#L89)
