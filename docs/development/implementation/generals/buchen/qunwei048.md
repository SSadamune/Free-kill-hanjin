# QUN&WEI048 张鲁

不臣篇普通武将。武将 ID 为 `ziqiao_heg__qunwei048`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-wei048-zhanglu.md)

<a id="qunwei048-1"></a>

## 〖米教〗

> 出牌阶段限一次，你可以令一名与你手牌数之差至多为2的其他角色将手牌调整至与你相同。若其因此摸牌，你可以对其造成1点雷电伤害；若其因此弃牌，你可以令其回复1点体力。

〖米教〗选择一名与张鲁手牌数之差不超过 2 的其他角色，将其手牌数调整至与张鲁相同；再根据对方调整手牌时实际执行的是摸牌还是弃牌，分别开放对其造成 1 点雷电伤害或令其回复 1 点体力的选项。 接线入口为 `active`。 [ziqiao__skill_qunwei048_1](../../../../../pkg/ziqiao_buchen/skills/skill_qunwei048_1.lua)

<a id="qunwei048-2"></a>

## 〖归安〗

> 当作为大势力的势力变化后，你可以令一至两名势力大小与你相同的角色各摸一张牌。

[开局确定势力](../../../../rules/faction-ban.md#锁定势力)开启时，游戏开始单独提供一次选人机会，沿用通常的势力大小筛选。起手牌移动已记录初始大势力集合时也可发动。确认选人即确认发动，取消时不明置。[模式专项](../../../../../tests/locked_factions.lua)

[〖归安〗](../../../../../pkg/ziqiao_buchen/skills/skill_qunwei048_2.lua)比较变动前后的大势力集合。大势力变化后，从在场角色中按张鲁当前的大小势力类别筛选。张鲁与候选人共用国战的大小势力判定。有大势力时，双暗张鲁本人和其他势力未定角色均可作为小势力角色入选。确认后才亮将，本次按已选目标摸牌。若亮将又改变了大势力集合，下一次询问重新筛选。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-wei048-zhanglu.md#验收场景)

- [MijiaoEqualHandsDoesNothing](../../../../../tests/buchen_upper.lua#L79)
- [GuianHiddenUsesSmallThenRevealedUsesBig](../../../../../tests/buchen_upper.lua)：暗置时按小势力、亮将后按大势力筛选目标。
- [GuianHiddenSelfAndOtherSmallInClient](../../../../../tests/buchen_upper.lua) 复现新包 21。陶璜已亮，鲁芝亮副将使晋成为大势力。四号位双暗张鲁、曹婴可选自己与董昭，各摸一张。另一个双暗角色也可选，两名晋角色不可选。张鲁亮将后魏、晋并列大势力，再次询问只列出这两个势力的四人，取消不多摸。
