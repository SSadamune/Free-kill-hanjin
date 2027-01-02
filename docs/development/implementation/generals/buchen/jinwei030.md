# JIN&WEI030 司马孚

不臣篇普通武将。武将 ID 为 `ziqiao_heg__jinwei030`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-wei030-simafu.md)

<a id="jinwei030-1"></a>

## 〖彰定〗

> 锁定技，摸牌阶段开始时，你的手牌数、体力值、与你势力相同的角色数每有一项最多，你弃置一张牌，若均不为最多，你跳过本回合出牌和弃牌阶段。你的摸牌阶段摸牌数+3。

〖彰定〗在摸牌阶段开始时分别比较手牌数、体力值和同势力角色数这三项，每项只要达到全场并列最多就会计入弃牌数；只有这三项均不为最多时，才会跳过本回合的出牌阶段和弃牌阶段。命中弃牌分支但没有可弃牌时不记录发动，已明置的摸牌数加三照常生效。 接线入口为 `fk.EventPhaseStart`、`fk.DrawNCards`。 [ziqiao__skill_jinwei030_1](../../../../../pkg/ziqiao_buchen/skills/skill_jinwei030_1.lua)

<a id="jinwei030-2"></a>

## 〖恸君〗

> 其他大势力角色进入濒死时，你可以选择一张手牌，交换其一张手牌。

〖恸君〗在其他大势力角色进入濒死状态时发动，用于选择自己的一张手牌与该角色的一张手牌进行交换。 接线入口为 `fk.EnterDying`。 [ziqiao__skill_jinwei030_2](../../../../../pkg/ziqiao_buchen/skills/skill_jinwei030_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。比较交牌与取牌价值，友方濒死时优先考虑交出【桃】。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-wei030-simafu.md#验收场景)

- [ZhangdingCountsTiedMaximaAndAddsThreeDraws](../../../../../tests/buchen_lower.lua#L22)

基础反馈 #267　〖恸君〗发动和交换手牌前均检查原濒死角色是否仍在场。势力人数和死亡的关系见[势力与身份](../../mode-rules.md#势力与身份)。
