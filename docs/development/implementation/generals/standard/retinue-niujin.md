# 牛金

[翼从索引](../retinues.md)

<a id="niujin"></a>

## 牛金

- **标识与依据**：翼从 ID `ziqiao_heg__retinue_niujin`，技能 ID `ziqiao__retinue_skill_niujin`；源码 [retinue_skill_niujin.lua](../../../../../pkg/ziqiao_generals/skills/retinue_skill_niujin.lua)。规则见[标准武将表](../../../../rules/standard-generals.md)翼从牛金与 [docs/rules/general-principles.md](../../../../rules/general-principles.md)。

牌面原文见[石激桑武将列表.json](../../../../../assets/docs/石激桑武将列表.json#L5005)的统领条目。

> 与你势力相同的角色回合结束时，你可以使用每种类别至多各一张牌，你以此法杀死角色后摸三张牌。

- **实现与接口**：
  - `fk.TurnEnd` 全局触发，目标为同势力角色（含自己）；同势力角色回合结束时，可使用基本／锦囊／装备每类别至多各一张牌；以此法杀死角色后摸三张牌。
  - 发动时直接进入自由用牌请求。每次用牌后按实际用牌类别缩减下一次请求的候选和提示，取消或用完三类即结束。公共入口允许武圣、血海魔王樽等需要用牌时可用的技能，排除【闪】等被动牌并复核禁止和目标。合法用牌设置 `bypass_times` 和 `extraUse`。
  - 来源写入本次 `use.extra_data`。翼从效果的全局监听在 `fk.Death` 追溯 `GameEvent.UseCard`，记录本次用牌的击杀者。死亡弃牌、击杀奖惩和君死转野完成后，`fk.Deathed` 才令仍在场的击杀者摸三张，不要求其仍持有翼从效果。
- [翼从专项](../../../../../tests/wei_retinues.lua)用【杀】分别击杀同势力和不同势力角色。进入死亡后时机时，前者已弃光手牌和装备，后者已摸一张击杀奖励。随后各摸三张，最终手牌分别为三张和四张，牛金发动次数均为一次。[共享验证证据](../verification-evidence.md#牛金奖励根因)
- **未完成与边界**：每类别用牌的真实客户端面板未人工验收；若后续改用牌流程，需复核 `extra_data` 来源追溯仍只奖励一次。
