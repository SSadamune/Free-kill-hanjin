# WEI&WU050 诸葛诞

不臣篇普通武将。武将 ID 为 `ziqiao_heg__weiwu050`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-wu050-zhugedan.md)

<a id="weiwu050-1"></a>

## 〖功獒〗

> 锁定技，你杀死角色时，将奖惩改为对其势力其他角色各造成1点伤害；此回合结束时，若其势力角色均死亡，你获得一个额外的回合。

〖功獒〗在诸葛诞杀死角色时，用“对该死者势力的其余角色各造成 1 点伤害”来替代本次原本的击杀奖惩；并在该回合结束时检查死者所在势力的角色是否已经全部死亡，满足时令诸葛诞获得一个额外回合。 接线入口为 `fk.Death`、`fk.TurnEnd`。 [ziqiao__skill_weiwu050_1](../../../../../pkg/ziqiao_buchen/skills/skill_weiwu050_1.lua)

<a id="weiwu050-2"></a>

## 〖举义〗

> 此武将牌首次明置后，你可以卜算X，摸X张牌（X为势力数），然后若此武将为主将且所有角色确定势力，你成为野心家并获得对应标记。

〖举义〗仅限此武将牌首次明置后触发，其中的卜算、摸牌以及后续成为野心家的身份变化按顺序分段处理。 接线入口为 `fk.GeneralRevealed`。 [ziqiao__skill_weiwu050_2](../../../../../pkg/ziqiao_buchen/skills/skill_weiwu050_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L652)。比较卜算、摸牌与主将转为野心家对现有阵营的影响，区分主副将和明置状态。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-wu050-zhugedan.md#验收场景)
