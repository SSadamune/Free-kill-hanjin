# AM(WEI077) 曹爽

不臣篇专属野心家。武将 ID 为 `ziqiao_heg__am_wei077`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/am-wei077-caoshuang.md)

<a id="am-wei077-1"></a>

## 〖念增〗

> 摸牌阶段，若你的手牌不为最多，你可以多摸两张牌；出牌阶段开始时，若你的体力不为最多，你可以视为使用一张【杀】；弃牌阶段开始前，若你的装备区牌不为最多，你可以跳过此阶段。

〖念增〗的三项效果在各自对应的时机分别检查手牌数、体力值与装备区牌数。 接线入口为 `fk.DrawNCards`、`fk.EventPhaseStart`、`fk.EventPhaseChanging`。出牌阶段开始的虚拟【杀】复用机器人攻击估值，收益不足时放弃。 [ziqiao__skill_am_wei077_1](../../../../../pkg/ziqiao_buchen/skills/skill_am_wei077_1.lua)

<a id="am-wei077-2"></a>

## 〖擅专〗

> 其他角色的判定阶段开始时，你可以将“念增”中的一个“不为最多”改为“唯一最多”，然后令其此阶段场上视为有【乐不思蜀】或【兵粮寸断】。

询问是否发动〖擅专〗时，客户端将该技能的原生单选请求显示为三行两列的弹窗，并在底部提供取消按钮。已修改条件仍占原行，该行的两个选项停用。选中时回传原生选项 ID 列表，取消时回传空列表。接线入口为 `fk.EventPhaseStart`、`fk.EventPhaseProceeding`。[技能实现](../../../../../pkg/ziqiao_buchen/skills/skill_am_wei077_2.lua) · [弹窗](../../../../../pkg/ziqiao_mode/qml/ShanzhuanChoiceBox.qml)

[机器人策略](../../robot-ai.md#逐技能策略总表)。头像用同一条“擅专”标签按手牌、体力、装备顺序列出已改项。弹窗、详情和〖念增〗动态描述共读这份记录。机器人排除同名重复、无法跳过的阶段和反转判定收益，按剩余次数预留机会，比较判定收益与失去额外摸牌、出【杀】或跳过弃牌的代价。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/am-wei077-caoshuang.md#验收场景)

- [ShanzhuanOneRequestAndOneJudgmentForDuplicate](../../../../../tests/buchen_versions.lua#L45)
- [CaoShuangTiesFailBothConditions](../../../../../tests/buchen_versions.lua#L73)
