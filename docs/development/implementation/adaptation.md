# 应变规范：实现与验证

游戏语义见[对应规则](../../rules/adaptation.md)；当前实装与待办见[开发状态](../status.md)。本页保留接口、接线和验收依据，不替代规则裁定，历史覆盖说明不代表已完成全部人工验收。

## 1. 源码检查和依赖结论

- 本地 FreeKill v0.5.28 的 `lua`、`ltk` 及已安装内容未发现应变条件/效果结算器；核心仅提供 `Card.extra_data` 等通用扩展接口。
- 应变篇在官方 `Qsgs-Fans/gamemode` 扩展中：`pkg/gamemodes/rule_skills/variation.lua`、`pkg/variation_cards/` 和 `pkg/gamemodes/variation.lua`。
- 已下载到 `.dev/reference/gamemode`，提交固定在 `dependencies.lock.json` 的 `references` 字段。重建可运行 `python scripts/setup_dependencies.py --references`；普通运行不依赖参考目录。
- 上游规则按单个 `{条件, 效果}` 登记，原铜雀会一次放开所有条件，不满足汉晋“一次仅忽略一项”的规则；上游接口还须按当前引擎版本核对，不能直接复制后假定兼容。
- 上游仅供核对，不安装到运行环境 `packages`，不加载其原版应变牌、武将、身份模式或全局应变技能。汉晋实现独立元数据、规则模块和事件。

## 7. 元数据与扩展 API

实现：`pkg/ziqiao_mode/rules/adaptation.lua`；事件接入：`pkg/ziqiao_mode/skills/adaptation.lua`。

### 卡牌或转化牌明确附带条目

```lua
local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
A.setCardEntries(card, {
  { id = "skill_support", condition = "zhuzhan", effect = "execute_both" },
})
```

正式牌堆也可在独立卡牌的 `extra_data.ziqiao_adaptation` 中写入同样的条目数组。未写 ID 时按 `card:序号` 自动编号；本次使用增加的条目按 `use:序号` 编号。

反馈 243 的“目标-1”在移除成功后把该角色写入同一条应变战报。取消选择或未移除目标时不产生触发战报。

七张实体雷杀与虚拟雷杀共用 `ziqiao__thunder__slash` 和 `ziqiao__thunder_slash_skill`。实体牌按牌位登记元数据并生成动态描述。势备篇 ♠9、♠10 追加孤军原文「此牌无视次数。」；势备篇 ♣5、♠J 显示合纵；标准版一 ♣6 与标准版二 ♣7、♣8 使用基础描述。虚拟雷杀使用基础描述，技能另行赋予应变时按实际条目展示。扩充正式牌堆时须按牌位核对应变元数据。

### 本次使用增添条目、给予一个忽略令牌

```lua
A.addEntry(use, { id = "skill_extra", condition = "gujun", effect = "damage" })
A.grantIgnore(use, "providing_skill", "skill_extra") -- 仅此一项
A.grantIgnore(use, "another_effect")                -- 一个令牌，未指定则选择一项
```

这些接口 MUST 在本次应变准备前调用，通常在转化牌构建或 `PreCardUse` 阶段完成。准备阶段固定条目与令牌；即使默认逐项重检条件，也不得在准备完成后偷偷增加条目或无视来源。

### 识别与后续技能监听

- `A.isAdaptationCard(card, use?)`：识别明确拥有条件和效果的牌，包括技能赋予的虚拟牌和使用级附加条目。
- `A.getResult(use)`：本次执行结果，含 `triggered`、`triggered_count`、逐项记录和效果次数。
- `A.hasEffect(use, "execute_both")`：供独立卡牌的效果实现判断是否执行两种选项。
- `A.Triggered`：每个成功条目的触发事件，数据含 `use` 和本条目的 `entry` 结果。尚未实装的刘渊、贾充等应明确区分检查“是应变牌”还是检查“本次触发应变”。成功日志带使用者、实体牌及「条件→效果」，例如「一号位 的 【杀】触发了<富甲→伤害+1>」。

〖铜雀〗在 `fk.CardUsing` 决定是否发动，随后公共规则以低优先级逐项结算应变。询问时将可选效果与取消放在同一窗口，即使只有一个可选效果也显示其按钮。每个按钮显示应变效果和条件，询问时自然成立的条件追加「（已满足）」。这个状态只作提示，实际结算沿用逐项判定和只无视一项的规则。「无视次数」在更早的使用阶段锁定，不进入本次选择；尚待其他角色回应的助战没有已满足标记。
- `A.registerEffect(name, {apply = function(room, use, entry) ... end})`：注册明确的新效果。若是增减目标，须声明 `target_change = true` 并以布尔值返回是否实际改变目标。

内置效果：`draw`、`damage`、`disresponsive`、`add_target`、`remove_target`、`obtain_response_card`、`execute_both`、`ignore_times`。

其中 `execute_both` 提供语义标记与次数；【逐近弃远】等独立牌的实现主动读取并执行两个不同选项，而非将原效果再结算一次。

### 8.3 实现接口

- [【杀】共用的次数检查](../../../pkg/ziqiao_mode/rules/slash_use_timing.lua)在选牌和选首目标时调用 `A.ignoreTimesCandidate(room, player, card, use?)`。读取实际使用的牌和本次请求显式携带的条目，转化牌不继承素材的应变。满足条件时只给当前检查传入放宽次数的参数副本，保留原请求和目标的次数判定，供〖阙足〗确认时使用。
- `A.lockIgnoreTimes(room, use)`：幂等；在 `fk.PreCardUse` 调用，记录 `use.extra_data.ziqiao_adaptation_locked[entry.id]` 并按结果设置 `use.extraUse`。直接按规则 API 使用而未经过 `PreCardUse` 时，`A.prepare` 会补锁，但此时已晚于引擎记数，不能替代正式用牌路径。
- `A.conditionSatisfied(room, player, condition)`：五种条件的只读判定，供 `A.snapshot` 和选牌阶段共用；`zhuzhan` 仍需在实际结算时询问，不能提前判定。
- 孤军使用实际在场角色和公共势力比较。天兵人数修正由旗的技能计数适配独立提供，保留给技能人数统计与大小势力判断。[君张角专项](../../../tests/em_qun010_zhangjiao.lua)覆盖【无懈可击·孤军】、在场同势力角色、移出游戏、旗失效与超员。
- 卡的 `target_filter` MUST 继续执行攻击距离检查；无视次数只豁免次数，不改变距离、目标合法性或响应规则。

### 已有覆盖与剩余验收

已有回归包括：`tests/card_reuse.lua` 的逐近弃远先弃后取、水淹七军助战后先弃装备再伤害；`tests/adaptation.lua` 的增减目标取消及成功事件、单纯打出不触发应变；`tests/card_deck.lua` 的全部 16 组、35 张实体牌及具体牌位元数据。

反馈 254 涉及雷【杀】的首目标。普通、火、雷、冰【杀】共用次数检查。通常次数用尽且没有应变放行时，选牌入口检查在场角色的次数豁免、指定目标、距离和禁止条件。〖豹烈〗允许对符合条件的目标出牌，此牌仍计次。孤军满足时由 `PreCardUse` 独立锁定不计次效果，两者同时满足也只触发一次应变。[次数专项](../../../tests/ignore_times.lua)覆盖四种【杀】获赋应变前后的选牌和实际计次，以及转化结果、本次使用和指定条目令牌的作用范围。[交互专项](../../../tests/sp_skill_interactions.lua)通过汉晋出牌请求核对〖阙足〗的确认提示和回包。

专项回归已补齐：逐近弃远在距离 1、目标仅一张手牌或装备时通过真实助战先弃后无牌可取；实际使用孤军闪取得所响应牌的正确实体材料，纯打出不触发，并覆盖多材料、无材料及已离开处理区；富甲借刀在真实无懈与内部杀询问中均无法响应；全部 16 组、35 张实体牌的条目、提示、标记及动态牌面文本一致。

洞烛先机本身不在已确认的 16 组应变牌中，不应列为“应变执行两项”的待办。它的普通效果先观星操作牌堆顶、再摸两张，已通过真实用牌和观星请求核对牌堆／手牌顺序。`execute_both` 的专属顺序仍适用于上文的水淹七军和逐近弃远。

上述新增回归位于 `tests/card_reuse.lua` 与 `tests/card_deck.lua`。测试注入自定义应变条目时使用虚拟克隆牌及实体子牌，避免改写共享正式实体牌元数据污染后续场景。自动文本一致性不替代客户端渲染及真实联网界面的人工验收。

## 10. 现有实现的验收

`tests/mode_rules.lua` 覆盖国战公共规则与汉晋规则的实际挂接、回合开始明置主将/副将/全亮/取消、禁止明置，以及汉晋君主升变与原生转换的兼容。

`tests/adaptation_display.lua` 覆盖手牌标记与选牌提示、同名牌位隔离、多条目、虚拟牌与材料牌、标记清理和可见范围，以及五种条件的具体触发提示、失败/取消不提示、无视令牌、真实用牌入口与重复处理。

开局手牌由 `fk.AfterDrawInitialCards` 交给应变显示标记。汉晋手气卡复用原生 `Request`，每次实际发牌都更新对应角色的 `DrawInitialData.cards`。`tests/faq_core_rules.lua` 通过实际确认和取消请求核对重抽后的手牌及其标记入口。

运行 `python scripts/test.py`，或单独运行 `python scripts/test.py --file tests/adaptation.lua`。

覆盖虚拟牌与使用级条目识别、五种条件、强制独立结算、默认逐项重检（条件变为不满足及变为满足）、保留统一快照策略、策略在单次使用中固定、无视令牌延后使用、重入顺序保护、一令牌一条件、两来源令牌、目标选择取消与成功事件、助战同时竞速/只弃一张/非法回复过滤/无人助战/独立助战分别付费，以及真实使用最后一张手牌的空巢检测。测试只使用独立测试内容，不创建正式武将或装备。

`tests/ignore_times.lua` 额外覆盖：正式牌包中恰好两张登记孤军→无视次数的雷杀（♠9/♠10），不表示整个牌包仅有两张可用雷杀；并覆盖雷杀身份与雷电伤害、孤军/未确定势力/有同势力存活角色、次数已满/未满、距离仍受限、选牌与选目标无副作用、PreCardUse 锁定后状态变化不改变本次结果、锁定后本次不计数、孤军失去后下一次照常计数、咆哮/连弩只绕过上限且失去状态后计数仍保留、其它条目的逐项顺序与一令牌一项。〖豹烈〗场景直接使用已注册的夏侯霸。

助战名单以在场、未被指定和手牌数等公开信息生成，原生 `Request` 会公开询问进度。按具体牌类别限制支付和复核回复。实际支付成功时，本条目记录助战者 ID。`助战→目标+1` 用这个 ID 排除该角色，并按支付完成后的状态筛选其他合法目标。客户端收到已过滤的候选，服务端确认时使用相同约束重新校验。无视条件未产生助战者，其他条目也各用自己的记录。截诏的自我助战按每个未满足的独立条目分别询问，仅杨骏本人可支付，可用于牌面条件不是“助战”的条目；一次支付仍只触发该条目。尚未人工验证多人网络客户端的询问与取消请求展示。

正式扩展的 `pkg/ziqiao_mode/client.lua` 在汉晋模式的结算区脚注中将 `parseMsg(msg, true)` 的玩家名格式标签去除，实体牌及虚拟牌继承引擎通知路径；普通日志与其他模式保留富文本。`tests/han001_liuxie.lua:testCardFootnoteStripsRichTextOnlyInZiqiaoMode` 使用正式张虎&乐綝双将名及 `##UseCardTo` 消息，验证两条通知与隔离。脚注定向 59/59；纯打出闪回归曾因测试回复被隐张让的无懈询问提前消费而失败，现固定场景并明确排队取消无懈、再打出闪，断言 CardResponding 一次、CardUsing 零次及应变零次。卡牌定向 35/35，默认全量 765/765，详见[开发状态](../status.md)与[故障案例](../lessons.md#预排的闪回复被无懈询问提前消费)。实际 Qt 渲染未人工验收。
