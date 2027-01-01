# EM(QUN006) 君董卓

不臣篇君主。武将 ID 为 `ziqiao_heg__em_qun006`。武将一览使用君主显示名「君董卓」，`trueName` 仍为「董卓」用于配对与来源。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/em-qun006-dongzhuo.md)

<a id="em-qun006-1"></a>

## 〖浩劫〗

> 君主技，你拥有“魔军洗劫令”。

〖浩劫〗关联的君主大旗完整三段及两张附属技能卡详见下文。 接线入口为 `fk.Damage`。 〖浩劫〗为君主技，带锁定技标签，〖铁骑〗等令非锁定技失效的效果不能令其失效，依据见[君主技的标签](../../../../rules/general-principles.md#君主技的标签)。 [ziqiao__skill_em_qun006_1](../../../../../pkg/ziqiao_buchen/skills/skill_em_qun006_1.lua)

<a id="em-qun006-2"></a>

## 〖乱常〗

> 限定技，准备阶段，你可以令所有角色使用【酒】无次数限制且在共计三张【桃】和【酒】被使用过的回合内不能再使用这些牌，直到你下回合开始。你将场上或弃牌堆的【血海魔王樽】置入装备区。

机器人权衡取得【血海魔王樽】和使用额外【酒】的收益，以及本方的救援需求。原生回归固定君董卓为 1 点体力、空手。樽在弃牌堆时，他发动〖乱常〗一次并装备该樽。樽在摸牌堆时，他保留限定技。[机器人决策](../../robot-ai.md#逐技能策略总表) · [准备阶段回归](../../../../../tests/robot_limited_trigger.lua)

〖乱常〗发动后，全场在每个回合内共用三张【桃】与【酒】的使用额度：前三张可以正常使用，从第四张起所有角色都不能再使用【桃】或【酒】，此限制持续到君董卓自己的下回合开始。当前回合使用首张【桃】或【酒】后，君董卓的角色状态显示「乱常 N/3」，N 为当前回合全场合计已用张数。悬停可查看限制与已用数，换回合计数清零后隐藏，君董卓下个回合开始时效果结束。 接线入口为 `fk.EventPhaseStart`、`fk.TurnStart`、`fk.CardUsing`、`prohibit`、`targetmod`。 [ziqiao__skill_em_qun006_2](../../../../../pkg/ziqiao_buchen/skills/skill_em_qun006_2.lua)

<a id="em-qun006-3"></a>

## 〖欺天〗

> 锁定技，体力最多的角色视为在群势力角色攻击范围内，体力唯一最多的角色不能响应你使用的牌。

〖欺天〗的两段效果分别以“体力最多（含并列）”和“体力唯一最多”为条件，互不混用。 接线入口为 `atkrange`、`fk.CardUsing`。 [ziqiao__skill_em_qun006_3](../../../../../pkg/ziqiao_buchen/skills/skill_em_qun006_3.lua)

## 大旗与君主装备

大旗【魔军洗劫令】存放“奇珍”。群势力角色可移除副将，通过大旗选用〖焚城〗或〖乱武〗。两项技能分别记录全场使用次数。群势力角色回合外可将“奇珍”作为手牌使用、打出或弃置。[大旗入口](../../../../../pkg/ziqiao_buchen/skills/dongzhuo_flag.lua) · [【血海魔王樽】](../../../../../pkg/ziqiao_cards/skills/xuehai_mowangzun.lua) · [旗、附属技能卡原图](../../../../rules/generals/em-qun006-dongzhuo.md#君主大旗魔军洗劫令)

## 验证

〖焚城〗按上家以此法弃置的牌数确定下家门槛。若上家唯一一张装备牌被〖藏机〗防止移动，上家仍免伤，下家至少弃一张。上家仅弃【固国安邦】时，该牌移出游戏，上家免伤，下家须至少弃两张。[〖焚城〗结算](../../../../../pkg/ziqiao_buchen/upper/dongzhuo.lua)

- 机器人通过【杀】造成伤害后，从原生选牌请求选中敌方公开装备作为「奇珍」。[机器人原生用例](../../../../../tests/robot_ai.lua)

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/em-qun006-dongzhuo.md#验收场景)

- [MojunAlliesShareAssetsOutsideTurnIncludingMixedDiscard](../../../../../tests/buchen_upper.lua#L196)
- [LuanchangPeachAndWineShareQuotaAcrossPlayers](../../../../../tests/buchen_upper.lua#L217)
- [QitianTiesGrantRangeButDoNotBlockResponse](../../../../../tests/buchen_upper.lua#L237)
