# SHU&JIN096 霍弋

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shujin096`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-jin096-huoyi.md)

<a id="shujin096-1"></a>

## 〖忠绝〗

弃牌是首个动作。没有合格的弃牌候选时不发动，保留横置、叠置状态。弃牌请求与资格检查都计入可代弃的旗牌。

> 锁定技，当你受到伤害时，若你横置或叠置，你弃置至少一张牌并防止等量的伤害，然后若你没有手牌或体力值为1，你复原武将牌。

〖忠绝〗在霍弋处于横置或叠置状态并受到伤害时触发，根据实际弃置的牌数防止等量伤害，随后检查霍弋是否没有手牌或体力值为 1，满足任意一项则复原武将牌。弃牌询问显示本次伤害点数，至少弃置一张。 接线入口为 `fk.DamageInflicted`。 [ziqiao__skill_shujin096_1](../../../../../pkg/ziqiao_buchen/skills/skill_shujin096_1.lua)

<a id="shujin096-2"></a>

## 〖死拒〗

> 出牌阶段，你可以叠置，然后视为使用任意一种伤害锦囊牌〈孤军→不可抵消〉。

〖死拒〗须通过实际执行叠置来换取视为使用任意一种伤害锦囊牌，其〈孤军〉应变效果按本次用牌时的条件结算。牌名选择使用 `ComboBox` 显示牌名译文（原 `CardNameBox` 对万箭齐发显示空框），`view_as` 再按译文反查实际牌名。 接线入口为 `viewas`。 [ziqiao__skill_shujin096_2](../../../../../pkg/ziqiao_buchen/skills/skill_shujin096_2.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L276)。按叠置代价和孤军条件比较伤害锦囊及目标，使用面板提供的牌名译文。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-jin096-huoyi.md#验收场景)

- [SijuCardNameShowsReadableDefault](../../../../../tests/client_active_skills.lua)：死拒下拉框默认显示万箭齐发。
- [SijuCardNameLabelMapsBackToCard](../../../../../tests/buchen_middle.lua)：译文能反查回实际牌名。

- [ZhongjuePreventsDamageAndResetsBothStates](../../../../../tests/buchen_lower.lua#L72)
- [GongqingIgnoresZhongjueButPaysDiscard](../../../../../tests/buchen_lower.lua#L87)
