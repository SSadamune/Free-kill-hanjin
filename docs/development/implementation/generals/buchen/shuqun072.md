# SHU&QUN072 彭羕

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shuqun072`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-qun072-pengyang.md)

<a id="shuqun072-1"></a>

## 〖忿傲〗

> 当你受到伤害后，若你的手牌数小于等于体力上限，你可以展示手牌并令这些牌只能当【无中生有】使用，直到你回合结束。

〖忿傲〗会记录发动时展示的那批手牌，令它们只能当【无中生有】使用，效果持续至彭羕回合结束；此后新获得的牌不会因为进入手牌区而自动加入这批受限制的牌中。 接线入口为 `fk.Damaged`、`fk.TurnEnd`。 [ziqiao__skill_shuqun072_1](../../../../../pkg/ziqiao_buchen/skills/skill_shuqun072_1.lua)

<a id="shuqun072-2"></a>

## 〖矜才〗

> 每回合每颜色限一次，你使用目标唯一的普通锦囊牌可以多指定一个目标，该目标可以弃置所有手牌，然后取消之并令你失去1点体力。

〖矜才〗按所使用普通锦囊牌的颜色分别限制每回合发动一次，无色锦囊拥有独立额度；额外目标的询问使用技能名并提示：该目标可以弃置所有手牌来取消此牌对自己的目标并令彭羕失去 1 点体力。 接线入口为 `fk.AfterCardTargetDeclared`。 [ziqiao__skill_shuqun072_2](../../../../../pkg/ziqiao_buchen/skills/skill_shuqun072_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L578)。追加目标时合计主目标与子目标效果，并估算对方弃光手牌取消目标的可能。被追加者比较弃牌、免受效果和令发动者失去体力的收益。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-qun072-pengyang.md#验收场景)
