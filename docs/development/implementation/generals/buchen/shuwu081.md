# SHU&WU081 郝普

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shuwu081`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-wu081-haopu.md)

<a id="shuwu081-1"></a>

## 〖维谷〗

> 锁定技，当你指定或成为【杀】的目标后，你选择一项：1.摸一张牌并展示之；2.弃置一张牌。选择完成后，本回合你和对方均不能再使用此牌花色的牌。

〖维谷〗由郝普选择摸一张牌并展示，或者弃置一张牌；随后根据所摸或所弃置之牌的花色，同时限制郝普与该【杀】对应的另一方（使用者或目标）在本回合内不能再使用该花色的牌。 双方头像标签列出本回合受限的全部花色。自由出牌和询问使用时，受限手牌显示「维谷禁使用」水印；纯打出请求按原规则处理。 接线入口为 `fk.TargetSpecified`、`fk.TargetConfirmed`、`prohibit`。 [ziqiao__skill_shuwu081_1](../../../../../pkg/ziqiao_buchen/skills/skill_shuwu081_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。按可获得摸牌收益选择摸牌或弃牌，弃牌时优先低价值牌。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-wu081-haopu.md#验收场景)

- [WeiguUsesSuitOfDiscardAndOnlyBansUse](../../../../../tests/buchen_middle.lua#L57)
