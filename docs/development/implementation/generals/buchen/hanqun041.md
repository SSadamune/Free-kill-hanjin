# HAN&QUN041 于夫罗

不臣篇普通武将。武将 ID 为 `ziqiao_heg__hanqun041`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/han-qun041-yufuluo.md)

<a id="hanqun041-1"></a>

## 〖枭视〗

> 锁定技，你对体力值为1的角色使用牌无距离限制且不能被其响应。

〖枭视〗按每名目标角色当前的体力值进行判断：于夫罗对体力值为 1 的角色使用牌时，无距离限制且该角色不能响应此牌。 接线入口为 `targetmod`、`fk.TargetSpecified`。 [ziqiao__skill_hanqun041_1](../../../../../pkg/ziqiao_buchen/skills/skill_hanqun041_1.lua)

<a id="hanqun041-2"></a>

## 〖利动〗

> 锁定技，出牌阶段，若你此阶段未得到过牌，你的【杀】只能当【顺手牵羊】使用。

〖利动〗在每个出牌阶段单独记录于夫罗是否于本阶段得到过牌，此前摸牌阶段摸到的牌不计入在内。 接线入口为 `fk.EventPhaseStart`、`fk.EventPhaseEnd`、`fk.AfterCardsMove`。 [ziqiao__skill_hanqun041_2](../../../../../pkg/ziqiao_buchen/skills/skill_hanqun041_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/han-qun041-yufuluo.md#验收场景)

- [LidongOnlyBeforeFirstPlayPhaseGain](../../../../../tests/buchen_upper.lua#L131)
