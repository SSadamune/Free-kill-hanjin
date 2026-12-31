# QUN&HAN068 刘焉

不臣篇效忠版。武将 ID 为 `ziqiao_heg__qunhan068`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/qun-han068-liuyan.md)

<a id="qunhan068-1"></a>

## 〖自封〗

> 每回合限一次，其他角色使用或打出非转化的【闪】时，你可以将此牌当【乐不思蜀】置于判定区，或获得判定区里的【乐不思蜀】。

〖自封〗须在其他角色使用或打出非转化的【闪】时触发，刘焉可以选择将该【闪】当【乐不思蜀】置于判定区，或者改为获得判定区中已有的一张【乐不思蜀】。 接线入口为 `fk.CardUsing`、`fk.CardResponding`。 [ziqiao__skill_qunhan068_1](../../../../../pkg/ziqiao_buchen/skills/skill_qunhan068_1.lua)

[机器人策略](../../robot-ai.md#据险求安与悠悠)优先取回判定区的【乐不思蜀】。布置时比较〖据险〗的结算收益、再次取牌的机会和跳过出牌阶段的风险。[原生回归](../../../../../tests/robot_ai.lua)固定回合外、三张手牌、下一位轮到刘焉的局面，验证没有〖据险〗时放弃，获得〖据险〗后将其他角色打出的【闪】置入判定区。

<a id="qunhan068-2"></a>

## 〖据险〗

> 锁定技，你场上的延时锦囊牌判定条件反转；延时锦囊牌对你结算后，你摸一张牌，或弃置一张牌并对一名其他角色造成1点伤害。

〖据险〗会反转刘焉场上所有延时锦囊牌的判定生效条件，且每当延时锦囊牌对刘焉结算完毕后，刘焉可选择摸一张牌，或弃置一张牌并对一名其他角色造成 1 点伤害。 接线入口为 `fk.StartJudge`、`fk.CardEffectFinished`。 [ziqiao__skill_qunhan068_2](../../../../../pkg/ziqiao_buchen/skills/skill_qunhan068_2.lua)

机器人将〖据险〗角色所受【兵粮寸断】与【乐不思蜀】的负面估值降至 20%，将【闪电】的负面估值提高至 7 倍。[机器人策略与验证](../../robot-ai.md#据险求安与悠悠)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L564)。延时锦囊计入反转判定的影响，结算后比较摸牌与弃牌造成伤害的收益，并按实际候选选牌。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/qun-han068-liuyan.md#验收场景)

- [JuxianReversesRealIndulgenceAfterRetrials](../../../../../tests/buchen_versions.lua#L89)
