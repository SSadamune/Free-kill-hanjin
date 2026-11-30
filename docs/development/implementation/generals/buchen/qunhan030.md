# QUN&HAN030 刘表

不臣篇普通武将。武将 ID 为 `qiao_heg__qunhan030`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-han030-liubiao.md)

<a id="qunhan030-1"></a>

## 〖勘镇〗

> 出牌阶段限一次，你可将所有手牌置于牌堆顶并视为使用【联军盛宴】，其他目标摸牌后展示手牌，若有【杀】，你对其造成1点伤害。

〖勘镇〗先将刘表的所有手牌置于牌堆顶，再视为使用【联军盛宴】；其他目标实际执行摸牌后须展示其手牌，只有展示的手牌中含有【杀】时，刘表才对其造成 1 点伤害。 接线入口为 `active`、`fk.AfterCardsMove`。 [qiao__skill_qunhan030_1](../../../../../pkg/qiao_buchen/skills/skill_qunhan030_1.lua)

<a id="qunhan030-2"></a>

## 〖偏安〗

> 你可以将一张牌当【闪】使用或打出（须与被响应的牌颜色不相同），然后你与对方本回合不能再使用或打出此【闪】颜色的牌。

〖偏安〗会比较被响应的牌与用来转化的牌的颜色，确认颜色不同后，按转化成的【闪】的颜色限制双方在本回合内不能再使用或打出该颜色的牌。 接线入口为 `prohibit`、`fk.AskForCardUse`、`fk.AskForCardResponse`、`fk.CardUseFinished`、`fk.CardRespondFinished`。 [qiao__skill_qunhan030_2](../../../../../pkg/qiao_buchen/skills/skill_qunhan030_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-han030-liubiao.md#验收场景)

- [PiananRespectsColorlessOriginalAndBansBothPlayers](../../../../../tests/buchen_lower.lua#L114)
