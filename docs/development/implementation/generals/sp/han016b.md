# HAN016B 骆俊

[SP 索引](../sp.md) · [分包登记](../../../../../pkg/ziqiao_sp/data.lua) · [石激桑武将列表](../../../../../assets/docs/石激桑武将列表.json) · 规则依据：PR #106 图纸（`755dfb60`）

<a id="han016b-1"></a>

## 悯泽

> 出牌阶段限一次，你可以交给一名其他角色至多两张牌，若其得到牌前或你交出牌后手牌最少，你摸一张牌且此阶段此技能改为限两次。

`ziqiao__skill_han016b_1` 声明 `max_phase_use_time` 按出牌阶段标记 `ziqiao_sp_minze_twice-phase` 动态返回 1 或 2，并标注 `ziqiaoBasePlayOnce = true` 供张温〖合异〗在未改限两次前识别（改限两次后自动排除）。交牌前检查受牌人是否在全体在场角色中手牌最少，交牌后检查骆俊手牌是否最少，满足任一项即摸 1 张牌并置上限为 2（两项同时成立也只摸 1 张）。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_han016b_1.lua)

<a id="han016b-2"></a>

## 皆兵

> 与你势力相同的角色可以将包含两种颜色的所有手牌当【无懈可击】或无距离限制的【杀】使用。

`ziqiao__skill_han016b_2` 提供本人与同势力附着技 `ziqiao__jiebing_other&`（[`jiebing_other.lua`](../../../../../pkg/ziqiao_sp/skills/jiebing_other.lua)，由 `SP.syncJiebing` 统一同步）共用的转化入口，要求全部手牌至少两张且同时包含红色与黑色，仅可转化为普通 `ziqiao__nullification`（不可转国无懈）或 `ziqiao__slash`，且仅开放使用与无懈时机、禁止纯打出（如【决斗】）。[`sp_rules.lua`](../../../../../pkg/ziqiao_sp/skills/sp_rules.lua) 的 `targetmod` 为〖皆兵〗转化的【杀】赋予无距离限制，同时保留常规出杀次数与禁止指定检查。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_han016b_2.lua)

## 验证

- 覆盖刘宠（`ziqiao_heg__han016`）普通珠联、「分璧」角标、〖悯泽〗双条件同成立只摸 1 张且本阶段上限改 2（累计发动 2 次后禁用）；覆盖〖皆兵〗同势力附着技同步、全手牌双色转无距离【杀】与普通【无懈可击】，并验证部分手牌、全黑手牌、国无懈与纯打出均被拒绝。[原生用例](../../../../../tests/sp_batch06.lua)
