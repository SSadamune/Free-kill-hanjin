# JIN&QUN080 刘伶

不臣篇普通武将。武将 ID 为 `ziqiao_heg__jinqun080`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-qun080-liuling.md)

<a id="jinqun080-1"></a>

## 〖悠悠〗

> 锁定技，你的回合外，当你于一回合内第二次成为锦囊牌的目标后，你令此牌对你无效，然后摸一张牌，本回合移出游戏。

〖悠悠〗在刘伶的回合外、当他于同一回合内第二次成为锦囊牌的目标后触发：先令这张锦囊牌对刘伶无效，再令刘伶摸一张牌，最后将刘伶本回合移出游戏。 接线入口为 `fk.TargetConfirmed`。 [ziqiao__skill_jinqun080_1](../../../../../pkg/ziqiao_buchen/skills/skill_jinqun080_1.lua)

机器人对手按已公开的〖悠悠〗与当回合已被锦囊指定的次数选择目标，并在群体锦囊中比较其余目标的收益与刘伶摸牌的影响。[机器人策略与验证](../../robot-ai.md#据险求安与悠悠)

<a id="jinqun080-2"></a>

## 〖忽忽〗

> 限定技，当你进入濒死时，你可以令本回合你的所有牌移出游戏，且处于濒死的角色可以将其中一张牌当【酒】使用。

机器人在濒死时比较现有自救牌与可转化为【酒】的材料。[机器人决策](../../robot-ai.md#逐技能策略总表)

〖忽忽〗将刘伶自己的所有牌在本回合移出游戏，本回合内任意处于濒死状态的角色都可以将其中一张牌当【酒】使用。 接线入口为 `fk.EnterDying`、`fk.AskForCardUse`、`fk.TurnEnd`。 [ziqiao__skill_jinqun080_2](../../../../../pkg/ziqiao_buchen/skills/skill_jinqun080_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-qun080-liuling.md#验收场景)

- [HuhuReturnsUnspentCardsToHand](../../../../../tests/buchen_lower.lua#L156)
