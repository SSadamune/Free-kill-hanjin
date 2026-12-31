# QUN022B 郭氾

[SP 索引](../sp.md) · [分包登记](../../../../../pkg/ziqiao_sp/data.lua) · [石激桑武将列表](../../../../../assets/docs/石激桑武将列表.json) · 规则依据：PR #106 图纸（`755dfb60`）

<a id="qun022b-1"></a>

## 凶算

> 限定技，出牌阶段，你可以弃置一张手牌并对一名与你势力相同的角色造成1点伤害，然后摸三张牌，回合结束时复原其一个限定技。

与李傕同文同效，直接复用 [`ziqiao__skill_qun022a_1`](../../../../../pkg/ziqiao_generals/skills/skill_qun022a_1.lua) 及 [`ziqiao__bian_rules`](../../../../../pkg/ziqiao_mode/skills/bian_rules.lua) 的回合结束限定技复原逻辑，不另建副本。

<a id="qun022b-2"></a>

## 伺盗

> 每回合限一次，当你于一回合内连续对一名其他角色使用至少两张同色牌后，你可以将一张手牌当【顺手牵羊】对其使用。

`ziqiao__skill_qun022b_2` 在 `fk.CardUseFinished` 回溯本回合自己的 `GameEvent.UseCard` 顺序，核对紧邻上一张用牌与本次用牌颜色相同（含飞熊军连续两张无色虚拟牌）且均指定同一名在场、区域有牌的其他角色。单目标候选直接一步选一张手牌、多目标候选经 [`CardUseTargets.selectVirtualCard`](../../../../../pkg/ziqiao_mode/rules/card_use_targets.lua) 同步选牌选人，均使用 `bypassDistance` 策略忽略通常距离限制。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_qun022b_2.lua)

## 统领与飞熊军

在 [`pkg/ziqiao_sp/init.lua`](../../../../../pkg/ziqiao_sp/init.lua) 为 `ziqiao_heg__qun022b` 注册统领来源：提供已有普通翼从「飞熊军」（`ziqiao_heg__retinue_feixiongjun`），发动统领能力视为使用【火攻】（`ziqiao__fire_attack`），与李傕共用飞熊军实现。

## 验证

- 覆盖与李傕珠联、〖凶算〗以自己为目标弃 1 手牌受伤摸 3 并于回合末复原自身〖凶算〗、〖伺盗〗跨距离 2 连续红牌（含多目标）触发转化【顺手牵羊】与中间插黑牌打断连续的对照、郭氾配李傕移除副将发动统领【火攻】获得飞熊军及飞熊军连续两张无色虚拟牌触发〖伺盗〗。[原生用例](../../../../../tests/sp_batch05.lua)
