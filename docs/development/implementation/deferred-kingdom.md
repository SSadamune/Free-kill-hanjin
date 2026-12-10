# 延迟确定势力（Issue #2）

对应 [Issue #2](https://github.com/SSadamune/Free-kill-hanjin/issues/2) 与[多势力声明](../../rules/multi-faction-and-ambition.md#首次明置声明势力对应-issue-2)。规则时点由用户于 2026-12-03 确认。

## 范围与开关

| 模式 | 默认 | 开关 |
| --- | --- | --- |
| 汉晋大合集 `qiao_heg_mode` | 延迟 | 固定开启 |
| 平行全时空 `qiao_free_mode` | 延迟 | 「首次亮将时选择势力」，可关闭 |
| 锁定势力、地主、2v2、人机 | 原流程 | 不适用 |

设置键为 `qiao_defer_kingdom`，缺省视为开启；大合集模式由 `Deferred.enabled` 固定返回 `true`，锁定模式直接返回 `false`。自由模式关闭后，`Selection.choose` 仍在选将结束时逐人询问。

## 选将

- `Selection.choose(room, players, offers, assigned, defer)` 在 `defer` 为真时不调用 `Selection.askKingdom`。返回值新增第四项：每名玩家的全部合法势力。
- 为兼容暗将阶段既有的“预期势力”规则，第一项合法势力仍写入 `__heg_kingdom`、`__heg_init_kingdom` 作为内部占位；`player.kingdom` 保持 `unknown`。占位不向客户端公开候选，也不阻止首次明置时改选其他候选。
- 模式规则把候选存入房间标签 `qiao_deferred_kingdoms_v1`（按玩家 ID），不写玩家标记，避免候选势力随标记同步给其他客户端。
- 选将落将、客将入场记录和免费选将回退仍按正常流程执行；客将入场身份在真正确定势力时按所选势力重新记录。

## 首次确定

`deferred_kingdom.lua` 在扩展加载时包装一次 `ServerPlayer:revealGeneral`（及 `revealGenerals`），仅在汉晋房间、该玩家仍有候选且目标槽位确为 `anjiang` 时介入：

1. 若势力已经确定（例如升变、转野、归附先行发生），清除候选并交还原流程。
2. 野心家主将明置（含同时双亮与死亡翻牌）直接成为“野”，不再询问常规势力；君司马懿归附、君主死亡转野、建国等已确定野心的角色同样跳过。
3. 若本次亮将由响应效果指定了势力（`Deferred.force` / `revealAs`），直接使用该势力，不再询问。
4. 否则按“候选势力 ∩ 即将亮出的将牌势力 ∩ 已亮出将牌势力”计算可选集合，用 `Selection.askKingdom` 询问。正常配将的候选已经是交集；免费选将出现两牌无共同势力时，单亮按即将亮出的将牌收窄可选集，同时双亮与死亡翻牌保留全部候选。
5. 写入 `__heg_kingdom`、`__heg_init_kingdom`，记录客将入场身份并清除候选。引擎随后按既有 `revealGeneral` 流程把标记写入 `player.kingdom`。

效果需要先知道势力才能结算时，正常发动流程会先通过 `revealBySkillName` 明置提供技能的武将牌，因此势力询问发生在技能效果之前。响应类效果（【将略】、阵法召唤）在询问亮将前读取全部候选：

- `Deferred.includes(player, kingdom)`：尚未确定且候选包含该势力。
- `Deferred.cardSupports(player, isDeputy, kingdom)`：本次要亮的将牌本身支持该势力，避免提供选中后仍需改选的选项。
- 响应成功后用 `Deferred.revealAs` / `Deferred.revealGeneralsAs` 亮将，强制以响应所需势力完成确定。

### 普通变更、交换与移除

- 普通变更需要按角色所属势力检索新武将。技能只检查能否变更时，调用 `Change.candidates` 检查全部待选势力中是否有合法武将，此时不询问、不发将。实际执行 `Change.change` 或 `Change.changeDeputy` 时，若需要按所属势力取将，先经 `Ascension.determineForEffect` 让该角色声明，再从所选势力发将。旧暗牌不因此亮出。若声明势力人数已满，角色转野，普通变更仍从其脱离的势力取将。由技能明文指定候选势力或允许任意势力的检索，遵循该技能自己的限制。
- 普通交换要求两个被选位置均明置。双暗角色不能交换自己的两张暗牌，被拒后仍保留候选。普通暗将被移除时，引擎先明置原牌，首次声明势力，再由士兵占位。
- 暗置的专属野心家可直接离场。双暗公孙渊配孟达、原可选魏或蜀时，若公孙渊先被移除，技术上原配将记录随牌位变化失效。此时是否立即声明、若延后应保留哪些候选，待作者裁定。

## 既有规则的兼容

- 升变：君主升变与死亡继位的目标势力由君主版固定，不单独询问；尚未确定势力时，配将候选须与君主版势力（含野君司马懿原势力）有重合，多势力君主版取第一个重合势力。野心家效忠升变按升变后效忠版的多势力与开局配将候选取交集，交集仍有多个时由玩家在升变选项中选择；提交 `M.ascend` 时统一复核目标势力属于配将候选，升变成功后按确定势力刷新客将入场记录并清除候选。
- 君主死亡转野：只处理仍在游戏内且 `player.kingdom` 已等于死者势力的角色；移出游戏或尚未确定势力的角色不转野，也不再读取 `__heg_kingdom` 占位。
- 胜负判定：暗置且仍有多个候选的角色不能被替认为某一方；只有唯一候选时按该势力归并。
- 野将归附：`WildLord.join` 对尚未确定势力的角色保持暗置、记录嘉平归属并清除常规候选，避免明置时再从常规势力中选择。
- 客户端状态、AI 和旧技能读取 `__heg_kingdom` 时仍会看到第一项占位；这是兼容既有暗将预测逻辑的内部值，不代表已经公开或不能再改选。

## 接线与验证

- 入口：`pkg/qiao_mode/rules/deferred_kingdom.lua`；选将：`selection.lua`；落将：`mode.lua`；响应：`array_summon.lua`、`skill_shu023_1.lua`；升变与终局：`ascension.lua`、`ascension_rule.lua`；归附：`wild_lord.lua`。
- 设置界面：自由模式「国战模式规则」中的「首次亮将时选择势力」；文案在 `pkg/qiao_mode/init.lua`。
- 回归：`tests/deferred_kingdom.lua`（20 项）覆盖模式开关（含大合集忽略关闭配置）、选将不询问、首次明置询问、响应强制势力、非候选势力拒绝、单亮后不再重复询问、野心家主将直接转野、已明置槽位空操作守卫、自由选将跨势力同时双亮、常规/终局死亡翻牌、终局唯一双暗幸存者选势力，以及死亡继位/野君司马懿/升变客将入场记录刷新。另验证双暗普通变更从魏、蜀中选蜀后发三张蜀将，预检及空将池不提前声明，满员转野后按原声明势力取将，以及双暗交换被拒和普通暗副将移除。
- 既有相关套件：`tests/array_summon.lua`、`tests/guest_allegiance.lua`、`tests/fa_wild_lord.lua`、`tests/locked_factions.lua`、`tests/second_lord.lua`、`tests/wild_allegiance.lua`、`tests/mode_rules.lua`、`tests/faq_core_rules.lua`、`tests/qiao_scenarios.lua`、`tests/qiao_rules.lua` 均通过。
- 修复普通变更前，提交 `b52d6236` 的全量记录为 17/17 组、2,541/2,541 项通过。本次普通变更复跑延迟定势力 20/20、通用交换与变更 31/31、阵法召唤 13/13、含王平〖将略〗的权包专项 11/11、野君司马懿 20/20，合计 95/95。

## 边界

- 死亡翻牌：汉晋 `ascension_rule` 的 `GameOverJudge` 在判定胜负前先对仍暗置的非君主死者调用 `revealGeneral`，使终局击杀双暗多候选对手时也能先确定势力并参与胜负归并，同时正常更新牌面与技能来源、按规则结算超员转野；该询问与翻牌发生在 `fk.Death`（“死亡时”技能）之前，随后的死亡时技能与 `BuryVictim` 奖惩均按已确定的势力结算。君主死亡继位在更早的 `BeforeGameOverJudge` 需要死者势力，`flip_lord_for_death` 先确定势力并翻面，只补牌面技能，不触发 `GeneralShown` / `GeneralRevealed`。
- 终局唯一幸存者：当场上仅剩一名存活角色且该角色仍处于双暗多候选时，`Ascension.get_winner` 会先让其从候选中选择势力（野心家主将直接按“野”处理，常规选择仍检查人数上限超员），再汇总最终胜者名单。
- 机器人仍以第一项候选作为 `__heg_kingdom` 的默认预测；被询问时按界面默认回复选择第一项。
- 真人联机、重连后候选标签与客户端势力询问界面尚未人工点验。
