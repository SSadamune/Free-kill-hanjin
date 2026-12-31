# AM(JIN&WEI003) 司马昭

不臣篇专属野心家。武将 ID 为 `ziqiao_heg__am_jinwei003`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/am-jin-wei003-simazhao.md)

<a id="am-jinwei003-1"></a>

## 〖夙智〗

> 锁定技，回合内共计限三次：

〖夙智〗的三个分支合用司马昭自己回合内的三次发动额度。 接线入口为 `fk.DamageCaused`、`fk.CardUsing`、`fk.AfterCardsMove`、`fk.TurnEnd`、`fk.TurnStart`。 [ziqiao__skill_am_jinwei003_1](../../../../../pkg/ziqiao_buchen/skills/skill_am_jinwei003_1.lua)

<a id="am-jinwei003-2"></a>

## 〖昭心〗

> 当你受到伤害后，你可以展示所有手牌，然后与一名手牌数小于等于你的其他角色交换手牌。

〖昭心〗在司马昭受到伤害后可以发动，发动时必须先展示所有手牌，再选择一名手牌数小于等于自己的其他角色，与其交换全部手牌。 接线入口为 `fk.Damaged`。 [ziqiao__skill_am_jinwei003_2](../../../../../pkg/ziqiao_buchen/skills/skill_am_jinwei003_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表)。计入展示后整手交换的价值，从符合条件的角色中选择。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/am-jin-wei003-simazhao.md#验收场景)

- [SuzhiSharesThreeBranchesAndLoansLanggu](../../../../../tests/buchen_versions.lua#L176)
