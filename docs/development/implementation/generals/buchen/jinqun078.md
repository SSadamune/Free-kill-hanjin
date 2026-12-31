# JIN&QUN078 向秀

不臣篇普通武将。武将 ID 为 `ziqiao_heg__jinqun078`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-qun078-xiangxiu.md)

<a id="jinqun078-1"></a>

## 〖空吟〗

> 锁定技，其他角色的牌置入弃牌堆后，你将其中的装备牌置入装备区，然后弃置装备区牌至两张；弃牌阶段开始时，你弃置装备区牌，每弃一张便摸一张牌或令你本回合手牌上限+1。

〖空吟〗在牌置入弃牌堆后触发，需先检查这些牌在进入弃牌堆之前是否仍属于其他角色；来源区域仅检查手牌区（`Card.PlayerHand`）与装备区（`Card.PlayerEquip`），排除判定区及武将牌上／旁、君主大旗牌堆（如“烽火”“薪”）。接线入口为 `fk.AfterCardsMove`、`fk.EventPhaseStart`、`maxcards`。 [ziqiao__skill_jinqun078_1](../../../../../pkg/ziqiao_buchen/skills/skill_jinqun078_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。按装备价值安排置入顺序和弃牌，按当前手牌上限选择摸牌或提高上限。

<a id="jinqun078-2"></a>

## 〖有化〗

> 限定技，出牌阶段，你可以弃置四张花色各不同的牌，然后令一名角色回复体力至上限。

发动〖有化〗时，向秀必须弃置四张花色各不相同的牌，然后令一名角色回复体力至上限。 接线入口为 `active`。 [ziqiao__skill_jinqun078_2](../../../../../pkg/ziqiao_buchen/skills/skill_jinqun078_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-qun078-xiangxiu.md#验收场景)

- [YouhuaRequiresDistinctSuitsAndHealsFully](../../../../../tests/buchen_upper.lua#L92)
- [KongyinRequiresEquipmentToEnterDiscardFromAnOwner / KongyinIgnoresLordFenghuoSpecialPileAndJudgeArea](../../../../../tests/buchen_upper.lua#L750-L793)
