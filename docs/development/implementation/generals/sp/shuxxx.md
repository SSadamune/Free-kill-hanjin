# SHUXXX 夏侯岚

[SP 索引](../sp.md) · [分包登记](../../../../../pkg/ziqiao_sp/data.lua) · [石激桑武将列表](../../../../../assets/docs/石激桑武将列表.json) · 规则依据：PR #106 图纸（`755dfb60`）

<a id="shuxxx-1"></a>

## 岚切

> 当你弃置任意角色的牌后，你可以将弃置的牌置于武将牌上；每回合结束时，你将所有“岚切”牌当至多指定等量目标的【杀】使用，若对所有目标均造成伤害，本轮此技能失效，你可以将转化所用的牌交给任意名其他角色。

`ziqiao__skill_shuxxx_1` 在 `fk.AfterCardsMove` 中仅收集 `move.proposer == player` 且 `moveReason == fk.ReasonDiscard`、当前仍位于弃牌堆的弃置牌，发动后通过 `addToPile(SP.LANQIE_PILE, ...)` 置于武将牌上。每名角色的 `fk.TurnEnd` 时，将全部“岚切”牌合为一张无次数限制但仍遵守距离与攻击范围的【杀】，强制选择 1 至 `min(#pile, #legal)` 名合法目标使用；结算完毕检查 `use.tos` 内全部目标是否均受到伤害，若全中则立即设置 `SP.LANQIE_INVALID`（`-round` 标记，由 [`sp_rules.lua`](../../../../../pkg/ziqiao_sp/skills/sp_rules.lua) 的 `invalidity` 效果令本轮〖岚切〗失效，即便跳过分牌也照常失效），并调用 `room:askToYiji` 允许将仍在弃牌堆中的转化材料任意分配给其他角色。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_shuxxx_1.lua)

<a id="shuxxx-2"></a>

## 金契

> 锁定技，若你的配将为女性，☯️+2。

`ziqiao__skill_shuxxx_2` 作为锁定技骨架登记，实际配将体力修正与选将预览集中接入 [`pair_hp.lua`](../../../../../pkg/ziqiao_mode/rules/pair_hp.lua)（`JINQI_SKILLS` / `jinqiBonus` / `pairFishBonus`，开局按配将性别加 2 半格且随该武将牌在 `lock_opening` 锁定，局中变更入场按印刷 3 格处理）、[`selection.lua`](../../../../../pkg/ziqiao_mode/rules/selection.lua)（`yingqiStatus` / `yingqiPairs` 返回 `"jinqi"` 与 `+2` 预览加值）及 [`SelectionAscensionBadges.qml`](../../../../../pkg/ziqiao_mode/qml/SelectionAscensionBadges.qml)（「可金契」标签与五格阴阳鱼预览）。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_shuxxx_2.lua)

## 验证

- 机器人选将读取本次合法组合及半格体力变化，在提供能触发〖金契〗的合法组合时比较组合体力。原生选将回包继续由房间验证。[SP 机器人回归](../../../../../tests/robot_sp.lua)

- 覆盖显式编号 `SHUXXX`、蜀主客魏、关银屏／张星彩珠联与「稗说」角标；覆盖〖金契〗配三鱼女性得 4 上限 0 余鱼、配三鱼男性得 3 上限，以及选将「可金契」／五鱼预览随合法配将切换更新；覆盖〖岚切〗过河拆桥收牌、他人自弃不收、未全中不失效、全中失效并分牌及同轮后续弃牌不再收牌。[原生用例](../../../../../tests/sp_batch08.lua)
- 交换明置夏侯岚时，“岚切”实体牌通过公共武将牌堆随牌转移。全中后的本轮失效也随武将牌保留，原持有者清除相应记录。[交互回归](../../../../../tests/sp_skill_interactions.lua)
