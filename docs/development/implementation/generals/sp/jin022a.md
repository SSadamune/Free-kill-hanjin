# JIN022A 胡烈

[SP 索引](../sp.md) · [分包登记](../../../../../pkg/ziqiao_sp/data.lua) · [石激桑武将列表](../../../../../assets/docs/石激桑武将列表.json#L1932) · 规则依据：PR #106 图纸（`755dfb60`）

<a id="jin022a-1"></a>

## 弭乱

> 每回合限一次，当你使用牌指定其他角色为唯一目标时，你可以多指定至多X个目标（X为你与其之中有被满足的应变条件数）。

`ziqiao__skill_jin022a_1` 在 `fk.AfterCardTargetDeclared` 检查角色目标牌唯一目标且不为胡烈本人（每回合限一次）。调用 [`Adaptation.conditionSatisfied`](../../../../../pkg/ziqiao_mode/rules/adaptation.lua) 逐项检测 `fujia`、`kongchao`、`canqu`、`gujun` 四类角色状态（双方并列满足同一类只计一次，不含 `zhuzhan`），再利用公共 [`ExtraTargets`](../../../../../pkg/ziqiao_mode/rules/extra_targets.lua) 追加至多 X 名合法目标（带附带副目标的牌逐个经 `ExtraTargets.addTarget` 追加）。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_jin022a_1.lua)

<a id="jin022a-2"></a>

## 惠化

> 结束阶段，你可以选择一个势力，若此势力的所有角色本回合均成为过你使用牌的目标，你令这些角色各摸一张牌或各弃置一张手牌。

[`sp_rules.lua`](../../../../../pkg/ziqiao_sp/skills/sp_rules.lua) 在 `fk.TargetConfirmed` 记录每名角色本回合成为各用牌者目标的记录（`ziqiao_sp_targeted_ids-turn`，包含后来被【无懈可击】等抵消的牌）。`ziqiao__skill_jin022a_2` 于结束阶段筛出全部在场成员均已覆盖的常规势力，由胡烈择一并统一令该势力在场角色按行动顺序各摸一张牌或各弃置一张手牌。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_jin022a_2.lua)

## 验证

- 新包 18：八人原生房间里，胡烈在两个回合分别从出牌请求使用实体【决斗】，最初都只指定吴甲。放弃〖弭乱〗时只有吴甲受伤，结束阶段没有〖惠化〗询问。追加吴乙时甲乙都受伤，结束阶段可选吴，两人各摸一张。此路径在主线 `fa424512` 已通过。表中其余对局条件未知。[追加目标与结束阶段联测](../../../../../tests/sp_batch04.lua#L447)
- 覆盖胡烈与甲并列富甲且牌带助战时至多追加 1 目标、胡烈富甲配甲残躯可追加 2 目标、原牌已指定 2 目标不触发；覆盖仅指定吴势力一人不能发动惠化、同时指定吴势力两人（其中一人被【无懈可击】抵消）仍可选吴并令二人各摸 1 张。[原生用例](../../../../../tests/sp_batch04.lua#L333-L445)
