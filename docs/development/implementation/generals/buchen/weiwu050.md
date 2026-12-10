# WEI&WU050 诸葛诞

不臣篇普通武将。武将 ID 为 `qiao_heg__weiwu050`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-wu050-zhugedan.md)

<a id="weiwu050-1"></a>

## 〖功獒〗

> 锁定技，你杀死角色时，将奖惩改为对其势力其他角色各造成1点伤害；此回合结束时，若其势力角色均死亡，你获得一个额外的回合。

〖功獒〗在诸葛诞杀死角色时，用“对该死者势力的其余角色各造成 1 点伤害”来替代本次原本的击杀奖惩；并在该回合结束时检查死者所在势力的角色是否已经全部死亡，满足时令诸葛诞获得一个额外回合。 接线入口为 `fk.Death`、`fk.TurnEnd`。 [qiao__skill_weiwu050_1](../../../../../pkg/qiao_buchen/skills/skill_weiwu050_1.lua)

<a id="weiwu050-2"></a>

## 〖举义〗

> 此武将牌首次明置后，你可以卜算X，摸X张牌（X为势力数），然后若此武将为主将且所有角色确定势力，你成为野心家并获得对应标记。

〖举义〗在此武将牌首次明置后触发，先卜算、摸牌，再核验是否能转野。诸葛诞已被叛首拉拢时，保留加入的势力，本次不获得野心家标记。接线入口为 `fk.GeneralRevealed`。[技能实现](../../../../../pkg/qiao_buchen/skills/skill_weiwu050_2.lua) · [拉拢后明置主将的专项](../../../../../tests/rebel_spy.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-wu050-zhugedan.md#验收场景)
