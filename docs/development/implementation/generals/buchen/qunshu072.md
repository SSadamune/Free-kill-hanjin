# QUN&SHU072 刘琦

不臣篇普通武将。武将 ID 为 `ziqiao_heg__qunshu072`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-shu072-liuqi.md)

<a id="qunshu072-1"></a>

## 〖问计〗

> 出牌阶段开始时，你可以令一名其他角色展示并交给你一张牌，本回合你使用此牌不能被响应，若其与你势力不同，你交给其另一张牌。

〖问计〗会标记其他角色展示并交给刘琦的那一张牌，本回合刘琦使用该牌时不能被其他角色响应；若对方与刘琦势力不同，刘琦交还给对方的必须是另一张牌。 接线入口为 `fk.EventPhaseStart`、`fk.CardUsing`。 [ziqiao__skill_qunshu072_1](../../../../../pkg/ziqiao_buchen/skills/skill_qunshu072_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。按手牌数和敌友关系选人，分别处理展示交牌与异势力回赠。

<a id="qunshu072-2"></a>

## 〖屯江〗

> 结束阶段，若你于本回合使用过牌且未指定其他势力角色，你可以摸等同势力数的牌。

〖屯江〗在结束阶段回看本回合内刘琦实际使用过的所有牌及其指定过的目标角色。 接线入口为 `fk.TargetSpecified`、`fk.EventPhaseStart`。 [ziqiao__skill_qunshu072_2](../../../../../pkg/ziqiao_buchen/skills/skill_qunshu072_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-shu072-liuqi.md#验收场景)
