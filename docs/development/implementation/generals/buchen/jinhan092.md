# JIN&HAN092 刘氏

不臣篇普通武将。武将 ID 为 `qiao_heg__jinhan092`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-han092-liushi.md)

<a id="jinhan092-1"></a>

## 〖躬亲〗

> 轮次技，其他角色进入濒死时，你可以摸四张牌，然后弃置四张牌，若弃置了四种花色，你视为对其使用一张【桃】。

〖躬亲〗在其他角色进入濒死状态时可以发动，刘氏先摸四张牌，再弃置四张牌；如果实际弃置的四张牌包含全部四种花色，刘氏视为对该濒死角色使用一张【桃】。 接线入口为 `fk.EnterDying`。 [qiao__skill_jinhan092_1](../../../../../pkg/qiao_buchen/skills/skill_jinhan092_1.lua)

<a id="jinhan092-2"></a>

## 〖结草〗

> 当你进入濒死时，成为过你使用【桃】目标的其他角色依次可以对你发动“躬亲”（无视轮次技限制），直到有角色如此做。

刘氏进入濒死状态时，〖结草〗从记录中找出本局曾成为该角色使用【桃】目标的其他角色，包含其变更武将牌为刘氏之前的记录。 接线入口为 `fk.TargetConfirmed`、`fk.EnterDying`。 [qiao__skill_jinhan092_2](../../../../../pkg/qiao_buchen/skills/skill_jinhan092_2.lua)

## 验证

〖躬亲〗按刘氏执行弃置动作时的对象牌统计花色。若红桃【固国安邦】移出游戏，另三种花色各有一张进入弃牌堆，四种花色齐备，刘氏视为对濒死角色使用【桃】。〖结草〗调用同一段结算。[弃牌与救援](../../../../../pkg/qiao_buchen/middle/common.lua)

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-han092-liushi.md#验收场景)
