# HAN&JIN057 刘渊

不臣篇普通武将。武将 ID 为 `ziqiao_heg__hanjin057`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/han-jin057-liuyuan.md)

<a id="hanjin057-1"></a>

## 〖跃渊〗

> 当你使用应变牌时，你可以无视条件应变。若如此做，此牌结算后，你视为对X名其他角色使用【调虎离山】（X为此牌目标角色数）。

当刘渊合法使用一张应变牌时，〖跃渊〗允许他无视应变条件触发应变效果。 接线入口为 `fk.AfterCardUseDeclared`、`fk.CardUseFinished`、`targetmod`。 [ziqiao__skill_hanjin057_1](../../../../../pkg/ziqiao_buchen/skills/skill_hanjin057_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。按目标数与可移出的敌人数判断无条件应变，结算后重选等量目标。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/han-jin057-liuyuan.md#验收场景)
