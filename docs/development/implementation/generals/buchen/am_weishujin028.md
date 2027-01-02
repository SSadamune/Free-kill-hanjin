# AM(WEI&SHU&JIN028) 钟会

不臣篇专属野心家。武将 ID 为 `ziqiao_heg__am_weishujin028`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/am-wei-shu-jin028-zhonghui.md)

<a id="am-weishujin028-1"></a>

## 〖权计〗

> 当你受到1点伤害后，你可以摸两张牌，弃置一张牌；当你弃置任意角色的牌后，你可以将其中一张置于一名本回合未选择过的其他角色武将牌旁，称为“权”。你的手牌上限+X（X为有“权”的角色数）。

〖权计〗在钟会每受到 1 点伤害后可以摸两张牌并弃置一张牌；每当钟会弃置任意角色的牌后，可以将其中一张置于一名本回合尚未选择过的其他角色武将牌旁，称为“权”。 基础反馈 #269 按移动记录的弃置者（`proposer`）筛选，原持有者不决定发动权。buchen_versions 覆盖自弃、弃置他人牌和被弃置。接线入口为 `fk.Damaged`、`fk.AfterCardsMove`、`maxcards`。 [ziqiao__skill_am_weishujin028_1](../../../../../pkg/ziqiao_buchen/skills/skill_am_weishujin028_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L177)。受伤后摸牌并弃低价值牌，选刚弃置的牌与本回合尚未选择的角色。

<a id="am-weishujin028-2"></a>

## 〖纵恣〗

> 限定技，其他角色的回合开始时，若其“权”数大于其体力值，你可以将其本回合改为由你操纵。

机器人评估控制敌方这一回合的收益，并按控制者的立场处理被控席位的出牌请求。[机器人决策](../../robot-ai.md#逐技能策略总表)

〖纵恣〗要求目标角色的“权”数严格大于其体力值，钟会才能将其本回合改为由自己操纵，操纵期间的信息查看权限仍按受控角色自己的视角处理。 接线入口为 `fk.TurnStart`。 [ziqiao__skill_am_weishujin028_2](../../../../../pkg/ziqiao_buchen/skills/skill_am_weishujin028_2.lua)

<a id="am-weishujin028-3"></a>

## 〖谋谟〗

> 你可以将一名角色的一张“权”当本回合未使用过的单目标普通锦囊牌使用（仅可指定其为目标）。

〖谋谟〗需作为转化技实现，从一名角色武将牌旁取一张“权”转化为本回合未使用过的单目标普通锦囊牌使用；不能转化为【无懈可击】、【铁索连环】或【火烧连营】，且只能指定该角色为目标，同时仍须符合所转化锦囊牌本身的使用与目标限制。 接线入口为 `viewas`、`prohibit`、`fk.CardUsing`。 [ziqiao__skill_am_weishujin028_3](../../../../../pkg/ziqiao_buchen/skills/skill_am_weishujin028_3.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L112)。逐一评估可用的「权」和本回合尚未使用的牌名，仅对持有者使用。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/am-wei-shu-jin028-zhonghui.md#验收场景)

- [ZongziSwitchesActorsAndRestoresController](../../../../../tests/buchen_versions.lua#L109)
