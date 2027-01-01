# WEI&SHU079 孟达

不臣篇普通武将。武将 ID 为 `ziqiao_heg__weishu079`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-shu079-mengda.md)

<a id="weishu079-1"></a>

## 〖求安〗

> 当你受到伤害时，若你没有“函”，你可以将造成此伤害的牌置于武将牌上，称为“函”，然后防止此伤害。

〖求安〗要求孟达能够实际将造成伤害的牌置于武将牌上称为“函”；如果孟达已有“函”，或者该伤害没有可置入武将牌上的实体牌，则不能发动〖求安〗防止伤害。 接线入口为 `fk.DamageInflicted`。 [ziqiao__skill_weishu079_1](../../../../../pkg/ziqiao_buchen/skills/skill_weishu079_1.lua)

机器人比较本次实际防伤、收回「函」和下次准备阶段失去体力的收益。当前伤害会导致濒死时优先防伤。[机器人策略与验证](../../robot-ai.md#据险求安与悠悠)

<a id="weishu079-2"></a>

## 〖量反〗

> 锁定技，准备阶段，你获得“函”并失去1点体力，当你使用本回合以此法获得的牌对一名角色造成伤害后，你获得其一张牌。

〖量反〗在准备阶段要求获得“函”并失去 1 点体力，“并”连接的两项操作必须均可执行；同时跟踪本回合以此法获得的实体牌。 接线入口为 `fk.EventPhaseStart`、`fk.Damage`。 [ziqiao__skill_weishu079_2](../../../../../pkg/ziqiao_buchen/skills/skill_weishu079_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-shu079-mengda.md#验收场景)

- [QiuanRequiresPhysicalCardAndLiangfanRetrievesIt](../../../../../tests/buchen_generals.lua#L65)
