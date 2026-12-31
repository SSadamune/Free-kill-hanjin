# HAN&WU071 刘基

不臣篇普通武将。武将 ID 为 `ziqiao_heg__hanwu071`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/han-wu071-liuji.md)

<a id="hanwu071-1"></a>

## 〖居丧〗

取回拼点牌与同一时机的武将技能同级。原生回归覆盖先以〖居丧〗取回自己的【杀】，再以〖酣战〗取得另一张【杀】。[不臣篇专项](../../../../../tests/buchen_middle.lua)

> 当你的拼点牌亮出前，你可以令你的拼点牌点数-3，然后于拼点后获得你的拼点牌。

〖居丧〗在刘基的拼点牌亮出前决定是否发动：如果发动，刘基令自己的拼点牌点数 -3，并在拼点结束后获得自己的这张拼点牌。 接线入口为 `fk.PindianCardsDisplaying`、`fk.PindianFinished`。 [ziqiao__skill_hanwu071_1](../../../../../pkg/ziqiao_buchen/skills/skill_hanwu071_1.lua)

<a id="hanwu071-2"></a>

## 〖诫言〗

> 当你或体力值为1的其他角色成为伤害牌的唯一目标时，你可以与使用者拼点：若你赢，取消之；若你没赢，本回合此技能失效。

〖诫言〗在刘基本人或体力值为 1 的其他角色成为伤害牌的唯一目标时可以发动，与用牌者拼点；如果刘基赢则取消该目标，如果刘基没赢（含平点），则本回合内〖诫言〗失效。 接线入口为 `fk.TargetConfirming`。 [ziqiao__skill_hanwu071_2](../../../../../pkg/ziqiao_buchen/skills/skill_hanwu071_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/han-wu071-liuji.md#验收场景)

- [JusangLowersNumberAndRetrievesOwnCard](../../../../../tests/buchen_middle.lua#L23)
