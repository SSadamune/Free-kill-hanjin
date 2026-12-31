# WU&HAN062 留赞

不臣篇普通武将。武将 ID 为 `ziqiao_heg__wuhan062`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wu-han062-liuzan.md)

<a id="wuhan062-1"></a>

## 〖踵乂〗

> 其他角色的结束阶段，你可以失去1点体力，将一张牌当任意一种本回合被响应过的伤害牌使用，然后若你使用的牌造成伤害，你回复1点体力。

在其他角色的结束阶段，留赞发动〖踵乂〗时先失去 1 点体力，再将一张牌当一种本回合被响应过的伤害牌使用。发动询问会列出本回合可转化的伤害牌名称供提前查看，不在该步选择具体牌；确认后才进入转化选牌。 接线入口为 `fk.EventPhaseStart`、`fk.CardUseFinished`。 [ziqiao__skill_wuhan062_1](../../../../../pkg/ziqiao_buchen/skills/skill_wuhan062_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。查本回合被响应的伤害牌，比较失去体力、材料费用和命中后回复的机会。

## 验证

角色打出【杀】响应【南蛮入侵】后，该牌名会进入留赞在本回合结束阶段的转化选项。下一个回合重新统计。[结算回归](../../../../../tests/buchen_lower.lua)

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wu-han062-liuzan.md#验收场景)
