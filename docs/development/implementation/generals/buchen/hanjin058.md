# HAN&JIN058 呼延氏

不臣篇普通武将。武将 ID 为 `ziqiao_heg__hanjin058`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/han-jin058-huyanshi.md)

<a id="hanjin058-1"></a>

## 〖和附〗

> 锁定技，每回合限一次，当一名角色使用应变牌后，若其触发了此牌的应变效果，你与其各摸一张牌。

〖和附〗只统计确实触发了应变效果的应变牌使用，在每回合首次满足条件时触发，令呼延氏与该用牌角色各摸一张牌。 接线入口为 `fk.CardUseFinished`。 [ziqiao__skill_hanjin058_1](../../../../../pkg/ziqiao_buchen/skills/skill_hanjin058_1.lua)

<a id="hanjin058-2"></a>

## 〖雍仪〗

> 当你受到伤害后，你可以令一名有明置武将牌的其他角色选择一项：1.你暗置其一张武将牌（本回合不能再明置）；2.失去1点体力。

呼延氏受到伤害后，可发动〖雍仪〗选择一名至少有一张明置武将牌的其他角色；士兵、翼从和偏将牌不计入武将牌。可暗置位置只提供 `Quan.canHideGeneralPosition` 判定为可暗置的普通武将牌，君主与专属野心家只能令目标失去体力。 接线入口为 `fk.Damaged`。 [ziqiao__skill_hanjin058_2](../../../../../pkg/ziqiao_buchen/skills/skill_hanjin058_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。优先施压敌方，受影响者比较暗置与失去体力，发动者按公开技能价值选位置。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/han-jin058-huyanshi.md#验收场景)

- [HefuOnlyTriggersForFirstAppliedAdaptation](../../../../../tests/buchen_lower.lua#L38)
