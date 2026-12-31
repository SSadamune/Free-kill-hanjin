# WU&HAN030 虞翻

不臣篇普通武将。武将 ID 为 `ziqiao_heg__wuhan030`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wu-han030-yufan.md)

<a id="wuhan030-1"></a>

## 〖纵玄〗

> 当你的牌因弃置而置入弃牌堆后，你可以将其中任意张牌置于牌堆顶（每回合限三张）。

〖纵玄〗只能选择虞翻自己在本次弃置中进入弃牌堆的牌。 接线入口为 `fk.AfterCardsMove`。 [ziqiao__skill_wuhan030_1](../../../../../pkg/ziqiao_buchen/skills/skill_wuhan030_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L300)。按下家与牌值安排置顶，遵守本回合剩余张数。

<a id="wuhan030-2"></a>

## 〖直言〗

> 结束阶段，你可以令一名角色摸一张牌并展示之，若为装备牌，其使用之且回复1点体力。

〖直言〗令被选择的角色摸一张牌并展示，如果展示的是装备牌，则由该角色使用此装备牌并回复 1 点体力。 接线入口为 `fk.EventPhaseStart`。 [ziqiao__skill_wuhan030_2](../../../../../pkg/ziqiao_buchen/skills/skill_wuhan030_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。比较友方摸牌收益与装备牌带来的回复机会。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wu-han030-yufan.md#验收场景)

- [ZongxuanOrdersOnlyOwnDiscardsWithinRemainingQuota](../../../../../tests/buchen_generals.lua#L36)
