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
4. 否则按“候选势力 ∩ 即将亮出的武将牌势力 ∩ 已亮出的武将牌势力”计算可选集合，用 `Selection.askKingdom` 询问。正常配将的候选已经是交集；免费选将出现两牌无共同势力时，单亮按即将亮出的武将牌收窄可选集，同时双亮与死亡翻牌保留全部候选。
5. 写入 `__heg_kingdom`、`__heg_init_kingdom`，记录客将入场身份并清除候选。引擎随后按既有 `revealGeneral` 流程把标记写入 `player.kingdom`。

按[技能发动前的势力判断](../../rules/general-principles.md)，只有马腾、王平和张任的相关技能需要势力预检测。其他技能在选择时使用当时的实际势力。发动暗将技能仍由 `revealBySkillName` 明置技能来源。响应〖将略〗或阵法召唤时按全部合法候选判断。

- `Deferred.includes(player, kingdom)`：尚未确定且候选包含该势力。
- `Deferred.cardSupports(player, isDeputy, kingdom)`：本次要亮的武将牌本身支持该势力，避免提供选中后仍需改选的选项。
- 响应成功后用 `Deferred.revealAs` / `Deferred.revealGeneralsAs` 亮将，强制以响应所需势力完成确定。

### 普通变更、交换与移除

- 普通变更需要按角色所属势力检索新武将。技能只检查能否变更时，调用 `Change.candidates` 检查全部待选势力中是否有合法武将，此时不询问、不发将。实际执行 `Change.change` 或 `Change.changeDeputy` 时，若需要按所属势力取将，先经 `Ascension.determineForEffect` 让该角色声明，再从所选势力发将。旧暗牌不因此亮出。若声明势力人数已满，角色转野，普通变更仍从其脱离的势力取将。由技能明文指定候选势力或允许任意势力的检索，遵循该技能自己的限制。
- 普通交换要求两个被选位置均明置。双暗角色不能交换自己的两张暗牌，被拒后仍保留候选。普通暗将被移除时，引擎先明置原牌，首次声明势力，再由士兵占位。
- 公孙渊作为未效忠的专属野心家，主将暗置时同样受移除保护。双暗公孙渊配孟达，单亮孟达可声明蜀，响应蜀方〖将略〗直接定蜀。普通移除按原配将交集处理。例如主孟达、副郭嘉只可选魏，移除暗置郭嘉时按魏明置后由士兵占位，孟达以后亮主仍为魏。

## 既有规则的兼容

- 升变：君主升变与死亡继位的目标势力由君主版固定，不单独询问；尚未确定势力时，配将候选须与君主版势力（含野君司马懿原势力）有重合，多势力君主版取第一个重合势力。野心家效忠升变按升变后效忠版的多势力与开局配将候选取交集，交集仍有多个时由玩家在升变选项中选择；提交 `M.ascend` 时统一复核目标势力属于配将候选，升变成功后按确定势力刷新客将入场记录并清除候选。
- 君主死亡转野：只处理仍在游戏内且 `player.kingdom` 已等于死者势力的角色；移出游戏或尚未确定势力的角色不转野，也不再读取 `__heg_kingdom` 占位。
- 胜负判定：暗置且仍有多个候选的角色不能被替认为某一方；只有唯一候选时按该势力归并。
- 野将归附：`WildLord.join` 对尚未确定势力的角色保持暗置、记录嘉平归属并清除常规候选，避免明置时再从常规势力中选择。
- [刘协〖密诏〗](generals/standard/han001.md#han001-2)在明置前按场上已确定的势力计数。刘协已确定势力才排除己方。客户端与服务端不使用占位或候选势力，服务端在 `on_cost` 保存交牌下限，明置后不再补选。
- 〖奋钺〗和〖灼峙〗只把已确定的势力计入阶段上限。〖诀别〗、〖轻辎〗和〖兴宫〗按实际同势力关系判断。〖识人〗按选人时的其他势力确定目标，明置后保留原选择。
- 只有服务端保留配将候选。兼容旧流程的 `__heg_kingdom` 占位不能用作已确定势力。

## 接线与验证

- PR #130 的 `tests/deferred_kingdom.lua` 通过 29/29。连同六项技能的定向回归共 47/47 通过。覆盖主副将刘协在明置前一次交足牌、无击杀者时声明非占位势力、被击杀时声明已满势力转野。两条死亡用例同时核对阵亡日志与最终身份。
- 入口：`pkg/qiao_mode/rules/deferred_kingdom.lua`；选将：`selection.lua`；落将：`mode.lua`；响应：`array_summon.lua`、`skill_shu023_1.lua`；升变与终局：`ascension.lua`、`ascension_rule.lua`；归附：`wild_lord.lua`。
- 设置界面：自由模式「国战模式规则」中的「首次亮将时选择势力」；文案在 `pkg/qiao_mode/init.lua`。
- 同一专项还覆盖模式开关（含大合集忽略关闭配置）、选将不询问、首次明置询问、响应强制势力、非候选势力拒绝、单亮后不再重复询问、野心家主将直接转野、已明置槽位空操作守卫、自由选将跨势力同时双亮、常规/终局死亡翻牌、终局唯一双暗幸存者选势力，以及死亡继位/野君司马懿/升变客将入场记录刷新。另验证双暗普通变更从魏、蜀中选蜀后发三张蜀将，预检及空将池不提前声明，满员转野后按原声明势力取将，以及双暗交换被拒和普通暗副将移除。
- 既有相关套件：`tests/array_summon.lua`、`tests/guest_allegiance.lua`、`tests/fa_wild_lord.lua`、`tests/locked_factions.lua`、`tests/second_lord.lua`、`tests/wild_allegiance.lua`、`tests/mode_rules.lua`、`tests/faq_core_rules.lua`、`tests/qiao_scenarios.lua`、`tests/qiao_rules.lua` 均通过。

## 边界

- 死亡翻牌时，引擎在 `BeforeGameOverJudge` 后读取 `role` 发送阵亡日志。普通死者先声明势力，按同势力人数上限同步日志身份。到 `GameOverJudge` 再由 `revealGeneral` 公布势力、翻牌并处理超员转野，不重复询问，也不占用普通首亮资格。君主在继位判断前直接确定势力并翻面。随后按实际势力结算死亡技能与奖惩。[天下纷势录](generals/fa/em-am-wei002-jin009.md)在 `Death` 刷新阶段补判双暗死者是否为〈孤军〉，在 `Deathed` 统一结算奖励。
- 终局唯一幸存者：当场上仅剩一名存活角色且该角色仍处于双暗多候选时，`Ascension.get_winner` 会先让其从候选中选择势力（野心家主将直接按“野”处理，常规选择仍检查人数上限超员），同步最终势力与战绩身份，再汇总最终胜者名单。
- 机器人仍以第一项候选作为 `__heg_kingdom` 的默认预测；被询问时按界面默认回复选择第一项。
- 真人联机、重连后候选标签与客户端势力询问界面尚未人工点验。
