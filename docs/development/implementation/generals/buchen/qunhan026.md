# QUN&HAN026 公孙瓒

不臣篇普通武将。武将 ID 为 `qiao_heg__qunhan026`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-han026-gongsunzan.md)

<a id="qunhan026-1"></a>

## 〖逐塞〗

> 当你使用【杀】对唯一目标造成伤害后，你可以令其选择一项：1.你获得其一张牌；2.你视为对其相邻的一名角色使用一张【杀】。

〖逐塞〗由受到伤害的唯一目标进行选择；若该角色选择令公孙瓒视为使用一张【杀】，则新【杀】的目标必须与该受伤角色相邻。 接线入口为 `fk.Damage`。 [qiao__skill_qunhan026_1](../../../../../pkg/qiao_buchen/skills/skill_qunhan026_1.lua)

<a id="qunhan026-2"></a>

## 〖雁行〗

> 阵法技，每回合各限一次，与你处于同一队列的角色获得【杀】/【闪】后，其可以展示此牌并交给此队列的另一名角色，然后摸一张牌。

〖雁行〗按获得【杀】与获得【闪】两种情况每回合分别计算次数，接收展示牌的目标仅限于同一队列中的另一名角色。服务端在 `on_cost` 复核回包：牌必须是本次候选中的实体牌、仍在持有者手牌中，目标也须来自同一队列；`on_use` 再对费用数据和实体牌做空值保护。请求期间牌被移走或回包含非法虚拟牌 id 时结束本次结算，不抛错、不写限次标记。 接线入口为 `fk.AfterCardsMove`。 [qiao__skill_qunhan026_2](../../../../../pkg/qiao_buchen/skills/skill_qunhan026_2.lua)

## 统领与翼从

公孙瓒使用【逐近弃远】提供【白马义从】。[翼从技能入口](../../../../../pkg/qiao_generals/skills/retinue_skill_baima_yicong.lua) · [统领费用与选择](../../../../rules/commander-retinue.md)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-han026-gongsunzan.md#验收场景)

- [GongsunZanGivesTheAcquiredSlashAndDraws](../../../../../tests/buchen_middle.lua)：正常展示、交牌与摸牌。
- [GongsunZanToleratesMissingCardAfterChoice](../../../../../tests/buchen_middle.lua)：回包中的实体牌在结算前失效时不抛错、不写限次标记。
