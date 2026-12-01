# QUN&WEI048 张鲁

不臣篇普通武将。武将 ID 为 `qiao_heg__qunwei048`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-wei048-zhanglu.md)

<a id="qunwei048-1"></a>

## 〖米教〗

> 出牌阶段限一次，你可以令一名与你手牌数之差至多为2的其他角色将手牌调整至与你相同。若其因此摸牌，你可以对其造成1点雷电伤害；若其因此弃牌，你可以令其回复1点体力。

〖米教〗选择一名与张鲁手牌数之差不超过 2 的其他角色，将其手牌数调整至与张鲁相同；再根据对方调整手牌时实际执行的是摸牌还是弃牌，分别开放对其造成 1 点雷电伤害或令其回复 1 点体力的选项。 接线入口为 `active`。 [qiao__skill_qunwei048_1](../../../../../pkg/qiao_buchen/skills/skill_qunwei048_1.lua)

<a id="qunwei048-2"></a>

## 〖归安〗

> 当作为大势力的势力变化后，你可以令一至两名势力大小与你相同的角色各摸一张牌。

〖归安〗比较变动前后的大势力集合，只要大势力集合发生变化，就可以按势力大小与张鲁相同的条件筛选摸牌角色。暗将张鲁的公开势力为 `unknown` 时仍按小势力参与判断，不再清空候选；亮将后按公开势力重新判断。  [qiao__skill_qunwei048_2](../../../../../pkg/qiao_buchen/skills/skill_qunwei048_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-wei048-zhanglu.md#验收场景)

- [MijiaoEqualHandsDoesNothing](../../../../../tests/buchen_upper.lua#L79)
- [GuianHiddenUsesSmallThenRevealedUsesBig](../../../../../tests/buchen_upper.lua)：暗置时按小势力、亮将后按大势力筛选目标。
