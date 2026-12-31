# JIN&QUN079 阮籍

不臣篇普通武将。武将 ID 为 `ziqiao_heg__jinqun079`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/jin-qun079-ruanji.md)

<a id="jinqun079-1"></a>

## 〖行慎〗

> 与你势力相同的角色受到伤害后，你可以摸一张牌，然后弃置至少X张牌（X为本回合此技能发动次数）。

发动〖行慎〗时，计算最低弃牌数 X 要将本次发动计入在内，且发动次数按回合重新计数。 接线入口为 `fk.Damaged`。 [ziqiao__skill_jinqun079_1](../../../../../pkg/ziqiao_buchen/skills/skill_jinqun079_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。将摸牌和本回合逐次增加的弃牌费用比较。

<a id="jinqun079-2"></a>

## 〖离伤〗

> 当伤害牌指定目标时，若本回合置入过弃牌堆的梅花牌数大于1，你可以取消任意个目标，然后当前回合角色可以令你本回合移出游戏。

〖离伤〗在伤害牌指定目标时触发，需检查本回合置入过弃牌堆的梅花牌数量是否大于 1；如果满足条件，阮籍可以取消任意个目标，随后由当前回合角色决定是否令阮籍本回合移出游戏。 接线入口为 `fk.TargetSpecifying`。 [ziqiao__skill_jinqun079_2](../../../../../pkg/ziqiao_buchen/skills/skill_jinqun079_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/jin-qun079-ruanji.md#验收场景)
