# SHU&QUN038 李严

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shuqun038`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-qun038-liyan.md)

<a id="shuqun038-1"></a>

## 〖督运〗

> 出牌阶段限一次，你可以选择至少两名座次连续的角色和一个方向，这些角色依次扣置一张手牌，依次交给此方向的相邻角色，然后与你势力相同的角色依次可以使用因此得到的牌。

〖督运〗分为三段依次执行：先由所选角色全部扣置一张手牌，再按指定方向依次交给各自相邻的角色，最后才由与李严势力相同的收牌角色依次决定是否使用因此得到的牌。扣置与传递只对实际经办者可见，交给的牌不对全场明置。 接线入口为 `active`、`prohibit`。 [ziqiao__skill_shuqun038_1](../../../../../pkg/ziqiao_buchen/skills/skill_shuqun038_1.lua)

<a id="shuqun038-2"></a>

## 〖横恣〗

> 当你使用装备牌后，你可以令一名角色本回合移出游戏。

〖横恣〗令角色移出游戏时，遵守当前回合角色及濒死角色的保护规则。 接线入口为 `fk.CardUseFinished`。 [ziqiao__skill_shuqun038_2](../../../../../pkg/ziqiao_buchen/skills/skill_shuqun038_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。按当前回合和手牌数决定是否移出敌人。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-qun038-liyan.md#验收场景)
