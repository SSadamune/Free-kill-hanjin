# 共享验证证据

本附录按武将与共用机制收录各交付版本的验收结论，供逐将页引用。最新验收见[开发状态](../../status.md)，维护粒度见[开发指南](../../README.md#记录粒度)。

## 牌堆顺序

新月杀 0.5.28 内置核心的[置顶与卜算](../skill-ui.md#牌堆顶与牌堆底的方向)定向回归 47/47。[〖勘镇〗](../../../../tests/buchen_lower.lua#L1014)从主动技回包进入原生排列请求，检查三张重排、旧版两行分放和重复牌回包。三种情况下，使用【联军盛宴】前均已空手，刘表和另一名目标依次摸到前两张，第三张仍在顶端。[〖绥抚〗](../../../../tests/han022_liuyu.lua#L83)核对放牌者。[卜算换牌和【洞烛先机】](../../../../tests/miaoxian_scry.lua)核对提示、交换位置、实际摸牌和牌堆底顺序。[机器人](../../../../tests/robot_skill_decisions.lua#L979)核对单行回包和最终牌序。

离屏 Qt 使用本体 `ArrangeCardsModel`、`ArrangeCardsBox`、牌与按钮组件，替代房间、翻译和回包接收端。三张牌时点牌不移出，拖第三张至首位并确认收到单行结果。卜算时两张移到底行后保持显示顺序。一至三张牌时标题均在框内。尚未真人联机或手机端复测。

## 角色同时移出与移回

[移出游戏](../mode-rules.md#移出游戏)在 #148 中使用新月杀 v0.5.25 逐个执行 `python scripts/test.py --file tests/<套件>.lua --timeout 180`。下列文件名按当前目录列出。

- [ziqiao_removed_cards](../../../../tests/ziqiao_removed_cards.lua#L218) 12/12。[词条例题](../../../../rulebook/terms/game-flow-terms/remove-player.md)对应的四项用例分别以【调虎离山】对照[〖寤寐〗与〖归安〗](../../../../tests/ziqiao_removed_cards.lua#L359)、[〖偏黯〗与〖率然〗](../../../../tests/ziqiao_removed_cards.lua#L413)，核对移出时的大势力变化、摸牌与回复，以及同时移回后的发动次数。核对【调虎离山】逐目标移出，同一效果同时移出，跨来源同时移回，防止移出、重复人选、另有移出效果未到期及跨座次的通知顺序。
- [miaoxian_turn](../../../../tests/miaoxian_turn.lua#L322) 10/10。〖寤寐〗弃【闪】后七名角色同时移出，回合末同时移回。两次均核对各通知时的在场人数及顺序。
- [sp_batch07](../../../../tests/sp_batch07.lua#L520) 10/10。〖偏黯〗中被抵消的目标与未被选中的角色同时移出。〖鸿举〗先令抵消【杀】的角色移出，后续目标按更新后的势力人数结算。

## 拔驾的延时结算

[〖拔驾④〗](nu/han043.md#han043-1)按下次实际出现的阶段结束时结算。#148 使用新月杀 v0.5.25，环境预检 `python scripts/test.py --file tests/test_support.lua --timeout 180` 通过 7/7，[弩包专项](../../../../tests/nu_generals.lua) `python scripts/test.py --file tests/nu_generals.lua --timeout 180` 通过 60/60。覆盖自己出牌阶段、他人摸牌阶段开始前正常进行或跳过、阶段结束时嵌套失去“舆”、回合结束时明置并在下一回合准备阶段结束时结算。另核对同批失去两张及头像待结算次数的显示数据与清除。

**当前回合角色死亡**　新月杀 v0.5.28 的内置核心与外置核心 `cb0edc6d` 均复现 [#149](https://github.com/SSadamune/Free-kill-hanjin/issues/149)。在原生房间中，杨奉&韩暹在他人的出牌阶段失去“舆”并登记一次〖拔驾④〗，随后回合角色在阶段结束前死亡，对局继续。该回合内杨奉&韩暹已失去 1 点体力、暗置武将牌，待结算次数清零。这是当前引擎行为，死亡时序的裁定仍待确认。

## 局中武将牌势力

原先禁群时，吴客将于吉在“戮”中不计势力，作为死者副将时也不能为〖焚心〗提供吴将候选。改用[房间有效势力](../guest-factions.md#技能查询武将牌的势力)后，原生专项共 55 项通过。

- [孙綝](../../../../tests/buchen_versions.lua)验证张陵、诸葛亮、于吉共摸三张，头像列出三势力，与吴将重复时须移去一张。〖凶虐〗覆盖双方【杀】增伤、受到非【杀】伤害减伤及群势力不增伤。
- [灵雎](../../../../tests/bian_han_wei_shu.lua)验证没有常规候选时可用吴将变更。[王平](../../../../tests/quan_han_wei_shu.lua)验证只提供同势力的暗置副将，另测[延迟确定势力](../../../../tests/deferred_kingdom.lua)。
- [孙资&刘放](../../../../tests/buchen_middle.lua)覆盖禁选原籍、客籍去重和多势力交集。[嵇康](../../../../tests/yinshi_selection.lua)覆盖备牌移出及个人换将权限。[君司马炎](../../../../tests/em_jin001_simayan.lua)覆盖取“赐”、送“赐”和自由选将。

<a id="miaoxian"></a>

## 妙仙普通武将

[逐将实现](miaoxian.md)对应[隐世·妙仙图纸](../../../rules/yinshi-miaoxian-generals.md)。在 FreeKill 0.5.25 和锁定依赖中执行 `python scripts/test.py --group miaoxian`。多项选择使用确定的输入，结算由原生房间执行。包括身份、珠联、首次明置、回合与轮次、用牌和打出、卜算交换、装备借用以及牌面可见性。

[离屏脚本](../../../../scripts/check_card_selection_ui.py)用 Qt 模拟点击和滚动，核对材料余量、装备座次、猜牌分类和回包。未做真人联机。图鉴搜索还检查了仅接受一个过滤参数的核心。〖问道〗旧测试先移开开局被弃的同名防具，保证测到敌方装备。

原生回归另覆盖〖分野〗转野资格、翼从效果迁移和【洛水之誓】入池，〖推演〗暗置时的交牌权限，势力锦囊移出游戏后的弃置与支付，“薪”代弃与〖寤寐〗留场目标，以及〖汇灵〗在真实锦囊抵消中的发动时机。

普通版以 `38227665` 的游戏代码执行 `python scripts/test.py --timeout 600`，18 组 2,803/2,803，零跳过。妙仙专项 59/59。另用[移牌可见性检查](../../../../scripts/check_move_visibility_ui.py)核对〖应验〗牌背提示与清除。安装包 1,972 个文件与源码、实测目录逐字节一致。

<a id="pr-135"></a>

## PR #135 客将头像、调试模式、选将和距离显示

2026-12-18 在开发分支 `codex/guest-profile-avatars` 的代码版本 `0cd2a64c` 运行 `python scripts/test.py --group mode --group cards --group client --timeout 300`。三组共 668/668 通过，无跳过。

| 组别 | 通过 | 本次重点 |
| --- | --- | --- |
| 模式 | 262/262 | [调试模式](../../../../tests/debug_mode.lua)的旧设置隔离、真人权限、八项操作、连续刷新与取消，另测自由选将和锁定势力。 |
| 卡牌 | 361/361 | [坐骑与距离明细](../../../../tests/ziqiao_dual_mounts.lua)，以及[【四海流钱】](../../../../tests/ziqiao_lord_equipment.lua)在庞德、韩遂分别担任主将时的两条回归。回放技能通知，对照明暗置前后的距离、标签及合法目标。 |
| 客户端 | 45/45 | [头像与技能查询](../../../../tests/client_query_paths.lua)覆盖客将图片 ID、暗置假技能、同名公开通知和撤回公开来源。 |

`python scripts/check_lua.py` 检查 1,262 个文件。`scripts/build_release.py` 构建的安装包经 `python scripts/verify_image_assets.py --release` 和干净解压复核，1,798 个文件的路径与字节均与源码一致。147 张客将图相对合入前均为原样改名。

离屏 Qt 使用安装包中的选将组件通过[选将布局与悬停](../../../../scripts/check_general_selection_ui.py) 13 个场景、[自由选将与客将显示](../../../../scripts/check_free_assign_ui.py) 7 项检查及[选牌与选人提示](../../../../scripts/check_card_selection_ui.py)回归。安装包头像组件以样例数据验证 40 个标签及悬停场景，含坐骑白字与技能加减值分行。[调试菜单](../../../../scripts/check_debug_ui.py)另用源码组件验证组合搜索、数值输入及刷新后恢复选择。房间或网络交互使用测试替身。

联测版 `release/9527` 的 `1a8a5232` 已通过 `python scripts/test.py` 全量 17 组、2,624/2,624 项。该版本另含其他分支改动。真人联网、重登及重连仍待实测。

<a id="yinshi"></a>

## 隐世分包

[逐将实现](yinshi.md)依据[隐世·妙仙图纸](../../../rules/yinshi-miaoxian-generals.md)。FreeKill 0.5.25 和锁定依赖下的 `python scripts/test.py --group yinshi` 驱动开局发框、隐士操作、确认和局中变更。[座次与重连](../../../../tests/yinshi_seats.lua)以预设输入连接两个客户端视角，核对轮转、确认先后、首轮行动和选将中的私有数据恢复。

[选将](../../../../scripts/check_general_selection_ui.py)和[图鉴](../../../../scripts/check_free_assign_ui.py)分别执行 Qt 离屏交互。使用真实卡牌、选将模型和按钮，Lua 数据与房间通信使用替身。真人联机、移动端和倒计时结束附近的网络延迟仍待检查。

[锁定势力测试](../../../../tests/locked_factions.lua)验证斗地主、二对二、人机对抗最低两框均无隐士，超时仍按获配势力配将。普通桌[选将测试](../../../../tests/yinshi_selection.lua)覆盖〖护民〗保留最后一组双将和可重铸时的预留、〖嗜戮〗收纳与弃置、〖摄诏〗按目标客籍变更。[〖任我〗跨阶段测试](../../../../tests/yinshi_renwo.lua)覆盖立即声明、单亮管宁、响应亮将、移去后仅余孟达和直接效忠。

[四人选将回归](../../../../tests/yinshi_renwo.lua#L121-L278)在平行全时空禁晋、允许魏并关闭客将。开启同名替换时，乙拿到效忠版司马昭，甲移去嵇康后再提交未获发的标准版，服务端只让甲回退。关闭同名替换时，两席分别按晋、魏入场，均不回退。[备牌回归](../../../../tests/yinshi_selection.lua#L291-L308)另验两个版本都因势力禁选时仅占一位，以及房主禁用的版本不占位。

同一席位在禁晋、魏并关闭客将时收到嵇康、标准版司马昭、张辽、刘备、关羽。移去嵇康后可把标准版司马昭换为效忠版，和张辽按魏上场。房主单独禁用效忠版时，弹窗不列出该版，直接提交会回退到刘备、关羽。[权限回归](../../../../tests/yinshi_selection.lua#L310-L337)检查禁包、野心家原版、其他席位和未获发的牌位。[离屏测试](../../../../scripts/check_general_selection_ui.py)在不更改初始牌名的情况下刷新权限，点击原生同名替换弹窗换入效忠版，再换回标准版。

[只有换版才能配将的四人房](../../../../tests/yinshi_renwo.lua#L264-L274)把关羽换成吕布，分别验证手动配将、直接请求重铸及请求超时。移去嵇康后没有重铸选项，服务端拒绝重铸，超时保留原候选并按魏落将。[牌位与重铸回归](../../../../tests/yinshi_selection.lua#L353-L392)另验非法回包、单个牌位不能兼任主副将、已有合法原配时保持原配，以及小将池补牌时只取走对应的实体牌。

隐士初次合入时按 `python -B -X utf8 scripts/test.py --group <组名> --timeout 900` 分组执行，18 组 2,865/2,865 通过，零跳过，含隐士专项 66 项。选将离屏 17/17，图鉴与头像离屏 11/11。另将四人房实际下发的候选和操作列表交给选将框，离屏核对重铸按钮隐藏且同名换版仍可用。安装包 1,944 个文件与源码、运行目录逐字节一致。与主线 `b180d52a` 合并验证，隐士、妙仙、模式、客户端和蜀将 5 组共 601 项及 4 项加载测试通过。

[隐士按钮与手牌显示修复](../skill-ui.md#同框处理隐士和客将)后，首屏和更新均通过客户端同型的 `variant` 信号传入。后续按[嵇康裁定](../../../rules/generals/ys006-jikang.md)取消了先决定去留的流程。[自由选将回归](../../../../tests/yinshi_seats.lua#L196-L302)从首发无隐士开始，通过同一请求换入六名隐士，核对五名隐士发动、管宁作副将、跨势力默认组合及调试副本回收。`python -X utf8 scripts/test.py --group yinshi --group mode --timeout 240` 通过隐士 72/72 和模式 317/317。[逐张重抽回归](../../../../tests/yinshi_selection.lua#L208-L289)核对开关客将、错位或过期请求、预留牌和小将池重铸。[多人确认](../../../../tests/yinshi_seats.lua#L433-L445)核对持有嵇康时直接提交合法双将，其他席的〖肇始〗随即关闭，本席迟到的〖任我〗请求无效。

安装包共 1,993 个文件，与源码和运行目录逐字节一致。用包内组件执行[选将离屏测试](../../../../scripts/check_general_selection_ui.py)，21/21 通过。九张候选时，首屏可配将，触摸置灰牌会请求查看详情，置灰牌与纯客将都显示「重抽」。选满双将后重抽另一张牌，再触摸第二排的「任我」圆钮，已选主副将顺序不变，原禁选牌可以选入。另一条路径直接确认双将。五名隐士发动后均检查居中竖排的绿边「已发动」，重铸空位不显示发动水印。另验〖肇始〗换座、重铸、〖护民〗反选与取消及确认、〖纡料〗手牌与手气卡、〖谦示〗首次与连续重摸及结束、管宁副将和撤销。

此前还从包中加载房间单选逻辑和变更框，离屏点击高岱通常发牌时的保留、手气卡、发动、继续、结束，以及管宁双亮后变更副将的选人和确定，核对回复。

<a id="pr-133"></a>

## PR #133 联测修复

2026-12-13 在锁定的 FreeKill 环境运行下列原生专项。每份套件可用 `python scripts/test.py --file tests/<文件名> --timeout 210` 复跑。

| 套件 | 通过 | 覆盖场景 |
| --- | --- | --- |
| [only_as.lua](../../../../tests/only_as.lua) | 33/33 | 〖傲才〗直接使用【闪】、鏖战【桃】当【闪】使用与打出、禁止被动牌、【借刀杀人】目标是否仍在范围内。 |
| [jin_information.lua](../../../../tests/jin_information.lua) | 8/8 | 〖识人〗在明置前确认目标，亮将定晋后继续声明、展示和取牌。已定晋时排除晋队友。 |
| [wei_phases.lua](../../../../tests/wei_phases.lua) | 20/20 | 〖轻辎〗双暗时无同势力目标，副将已亮时可自行发动亮将。 |
| [sp_batch08.lua](../../../../tests/sp_batch08.lua) | 10/10 | 〖罪论〗使用【无中生有】时摸到后续牌，保留未使用牌的顺序与可见性。 |
| [ziqiao_lord_equipment.lua](../../../../tests/ziqiao_lord_equipment.lua) | 29/29 | 庞德与韩遂主副将互换、暗置韩遂后〖马术〗的数量及【四海流钱】的合法目标。 |
| [battle_royal.lua](../../../../tests/battle_royal.lua) | 5/5 | 鏖战进入条件、触发顺序及【桃】当【杀】或【闪】的用途。 |

另从 [robot_ai.lua](../../../../tests/robot_ai.lua) 单独运行 `testBuchenAocaiUsesTheLegalCardFromTheNativePrivateRequest` 和 `testSihaiLiuqianTakesTwoCardsFromDistantEnemy`，两项通过。以上共 107/107。〖傲才〗的七个诸葛恪场景与〖识人〗的两个明置场景另各运行五轮，45/45 通过。客户端覆盖原生选牌与选人请求、确认回包及服务端结算。未做联网人工复测。基础 246 的原局差异未复现。

## 纵横捭阖

2026-11-30 使用锁定的 FreeKill 运行环境，通过 `python scripts/test.py --file tests/<文件名>` 单跑以下套件。默认全量结果见[当前验收基线](../../status.md#当前验收基线)。

| 套件 | 通过 | 实际入口 |
| --- | --- | --- |
| [zongheng_duanwei.lua](../../../../tests/zongheng_duanwei.lua) | 4/4 | 段煨进入正式将池，实际出牌阶段与伤害事件。 |
| [zongheng_generals.lua](../../../../tests/zongheng_generals.lua) | 21/21 | 正式技能回包、受授者跳过回合和进行额外回合、拼点、打出改判、伤害事件退出、合法目标数与无视防具。 |
| [client_active_skills.lua](../../../../tests/client_active_skills.lua) | 5/5 | 真实 ClientPlayer 出牌请求的按钮、选牌与目标查询；枚举包含六张纵横技能卡。 |
| [smoke.lua](../../../../tests/smoke.lua) | 3/3 | 客户端武将列表、分包翻译和模式接线。 |
| [em_wei001_caocao.lua](../../../../tests/em_wei001_caocao.lua) | 32/32 | 君曹操大旗与〖胆戾〗的原有用例，含缺少受伤者字段的通知。 |

验收使用引擎自带的 Lua 5.4 解析了 836 个文件。正式安装包的 1,385 个文件与源码逐字节一致，其中普通武将图 12 张、客将图 8 张沿用仓库原图。自动化未覆盖真人联网与重连。

## 汉区

<a id="han-historical-wiring"></a>

### 汉区历史接线修订

- 求援的优先目标和本次发动记录改挂 `UseCardData` 字段，避免 `extra_data` 在目标事件结束时被 AimData 旧值覆盖；谋溃的本次发动与反弃绑定改挂 `UseCardData` 字段，修复双选后抵消不触发反弃；劲弩实际使用也带 `bypass_times`，修复本阶段已出过【杀】时目标组合校验误挡技能视为使用的【杀】；西园军测试改为在出牌阶段内部 probe 公开／锁定／转化禁用与受伤取牌，再在 TurnEnd 后断言 `-turn` 清理，未放宽生产清理。

<a id="汉区"></a>

共享文件 [han_standard.lua](../../../../tests/han_standard.lua) 覆盖汉区没有独立专项的技能。默认套件与安装包验收见[汉区汇总](#han-run-summary)。

<a id="han004_zhangrang"></a>
### han004_zhangrang.lua

```text
python scripts/test.py --file tests/han004_zhangrang.lua --timeout 120
Ran 4 tests in 0.981 seconds, 4 successes, 0 failures
```

用例覆盖同一回合多次发动〖滔乱〗、回合末只询问一次及合并候选。

<a id="han005_hejin"></a>
### han005_hejin.lua

定向命令为 `python scripts/test.py --file tests/han005_hejin.lua --timeout 120`，3/3 通过。

<a id="han007_wangrong"></a>
### han007_wangrong.lua

本套件由[汉区默认验收](#han-run-summary)覆盖。

<a id="han008_fuhuanghou"></a>
### han008_fuhuanghou.lua

本套件由[汉区默认验收](#han-run-summary)覆盖。

<a id="han009_fuwan"></a>
### han009_fuwan.lua

本套件由[汉区默认验收](#han-run-summary)覆盖。

<a id="han012_caiyong"></a>
### han012_caiyong.lua

本套件由[汉区默认验收](#han-run-summary)覆盖。

<a id="han016_liuchong"></a>
### han016_liuchong.lua

本套件由[汉区默认验收](#han-run-summary)覆盖。

<a id="han017_liuyao"></a>
### han017_liuyao.lua

本套件由[汉区默认验收](#han-run-summary)覆盖。

<a id="han_retinues"></a>
### han_retinues.lua

本套件由[汉区默认验收](#han-run-summary)覆盖。

<a id="han-run-summary"></a>
### 汉区汇总

- 默认套件覆盖鏖战的【杀】／【闪】选择及〖滔乱〗结算。同一角色同回合多次发动〖滔乱〗，回合结束前只结算一次，候选取本回合指定目标的并集。
- 默认全量 567/567 通过。

```text
python scripts/test.py --timeout 120
Ran 567 tests in 83.184 seconds, 567 successes, 0 failures
```

- 安装包已检查包含 `ziqiao_hanjin/pkg/ziqiao_generals/skills/`、`util/`、`data/standard.lua`、`pkg/ziqiao_mode/client.lua` 与根 `ziqiao_hanjin/init.lua`，不包含 `tests/` 或 `scripts/`。
- 真人客户端交互未人工验收。

<a id="han-standard-boundary"></a>

## 魏区

<a id="wei-historical-wiring"></a>

### 魏区历史接线修订

- 伪溃私看由全体展示 `room:showCards(hand, player)` 改为真实私看 `room:viewCards(player, { cards = hand, skill_name = ..., prompt = ... })`，测试记录收件角色与牌集；长驱不再使用私有 `room:getTag`，新增公开事实层（`ziqiao_wei_damage_targets`）与模式级 `fk.Damage` 记录器，客户端与服务端读同一公开数据；伪溃 `can_use` 要求 `player.hp >= 1`，强袭要求体力至少 1 或拥有可弃武器牌（失去体力消耗不得超过当前体力，不把有可弃武器的强袭一并限制为体力至少 1）；驱虎 `winner ~= player`（含平局／空结果）走真实视为【杀】分支；鹰视新增 `skill_wei002_2.lua`。

<a id="魏区"></a>

<a id="wei_damage"></a>
### wei_damage.lua

```text
python scripts/test.py --file tests/wei_damage.lua --timeout 180
Ran 8 tests in 1.923 seconds, 8 successes, 0 failures
```

`initializeGenerals` 同步采用标记后重算 `maxHp/hp` 的夹具修正，避免同一随机初始双将问题影响行殇／节命等用例。

<a id="wei_support"></a>
### wei_support.lua

```text
python scripts/test.py --file tests/wei_support.lua --timeout 180
Ran 3 tests in 0.787 seconds, 3 successes, 0 failures
```

〖放逐〗用例为施放者固定 10 点体力，避免连续承伤进入濒死中断翻面断言。〖持重〗夹具要求见[持重夹具根因](#持重夹具根因)。

<a id="wei_phases"></a>
### wei_phases.lua

```text
python scripts/test.py --file tests/wei_phases.lua --timeout 180
Ran 14 tests in 3.281 seconds, 14 successes, 0 failures
OK
```

设变、巧变 90 秒超时根因见[设变巧变超时根因](#设变巧变超时根因)。

<a id="wei_active"></a>
### wei_active.lua

```text
python scripts/test.py --file tests/wei_active.lua --timeout 180
Ran 6 tests in 1.418 seconds, 6 successes, 0 failures
```

2026-11-14 连续 4 次运行均为 6/6：1.418、1.424、1.413、1.416 秒。同轮 [wei_retrial.lua](../../../../tests/wei_retrial.lua) 2/2。测试夹具根因见[魏包白板夹具](#魏包白板夹具)。

<a id="wei_retrial"></a>
### wei_retrial.lua

```text
python scripts/test.py --file tests/wei_retrial.lua --timeout 180
Ran 2 tests in 0.202 seconds, 2 successes, 0 failures
```

连续 2 次运行均为 2/2（0.202–0.208 秒）。

<a id="wei_retinues"></a>
### wei_retinues.lua

```text
python scripts/test.py --file tests/wei_retinues.lua --timeout 180
Ran 3 tests in 0.783 seconds, 3 successes, 0 failures
```

牛金奖励根因见[牛金奖励根因](#牛金奖励根因)。

<a id="wei_pair_hp"></a>
### wei_pair_hp.lua

```text
python scripts/test.py --file tests/wei_pair_hp.lua --timeout 120
4/4 通过
```

`python scripts/test.py --timeout 180` 全量 713/713 通过，覆盖六个蜀包专项及共享目标机制。Lua 语法检查通过。

### 魏区默认全量与发布

```text
python scripts/test.py --timeout 180
608 项通过，0 失败，退出码 0

python scripts/build_release.py
Built .dev/dist/qiao.zip，退出码 0
```

## 吴区

<a id="吴区"></a>

<a id="wu_support"></a>
### wu_support.lua

```text
python scripts/test.py --file tests/wu_support.lua --timeout 180
15 项通过、0 失败
```

代表性真实 `ClientPlayer` 用例验证无 `room` 字段下的结姻可用性与直谏候选。

<a id="wu_phases"></a>
### wu_phases.lua

```text
python scripts/test.py --file tests/wu_phases.lua --timeout 180
12 项通过、0 失败
```

测试文件返回套件描述符，独立执行本套件。

<a id="wu_damage"></a>
### wu_damage.lua

```text
python scripts/test.py --file tests/wu_damage.lua --timeout 180
22 项通过、0 失败
```

包含本组、太史慈与两翼从。

### 吴区默认全量与发布

```text
python scripts/check_lua.py
退出码 0

python scripts/test.py --timeout 180
Ran 657 tests in 107.552 seconds, 657 successes, 0 failures
退出码 0

python scripts/build_release.py
Built .dev/dist/qiao.zip
退出码 0
```

## 晋区

<a id="2026-11-15-晋标准包规则与实现路径审阅"></a>
## 晋标准包的规则来源

### 逐将规则入口

| 编号 | 武将 | 技能 |
| --- | --- | --- |
| JIN001 | 司马炎 | [垂统、兴图既有约定](../../../rules/generals/jin001-simayan.md) |
| JIN002 | 司马师 | [泰然、夷灭；腹心死士](../../../rules/generals/jin002-simashi.md) |
| JIN003 | 司马昭 | [昭然、挟征](../../../rules/generals/jin003-simazhao.md) |
| JIN004 | 贾充 | [通法、悖弑](../../../rules/generals/jin004-jiachong.md) |
| JIN005 | 羊祜 | [柔克、顺流](../../../rules/generals/jin005-yanghu.md) |
| JIN007 | 王元姬 | [识人、恤下](../../../rules/generals/jin007-wangyuanji.md) |
| JIN008 | 夏侯徽 | [宜室、识度](../../../rules/generals/jin008-xiahouhui.md) |
| JIN009 | 司马懿 | [权变、骤霆、应期](../../../rules/generals/jin009-simayi.md) |
| JIN010 | 张春华 | [伤逝、扼绝](../../../rules/generals/jin010-zhangchunhua.md) |
| JIN011 | 张虎&乐綝 | [果毅](../../../rules/generals/jin011-zhanghu-yuechen.md) |
| JIN012 | 羊徽瑜 | [慈威、弘训](../../../rules/generals/jin012-yanghuiyu.md) |
| JIN013 | 王濬 | [乘流、克清](../../../rules/generals/jin013-wangjun.md) |
| JIN014 | 文鸯 | [膂力、夺气；文虎](../../../rules/generals/jin014-wenyang.md) |
| JIN015 | 石苞 | [前驱](../../../rules/generals/jin015-shibao.md) |
| JIN016 | 张华 | [复礼、风物](../../../rules/generals/jin016-zhanghua.md) |

### 来源边界

- 〖泰然〗在 JSON 中写结束阶段，CSV 写回合结束时。按[逐将裁定](../../../rules/generals/jin002-simashi.md)，在回合结束前逐次处理。
- 〖骤霆〗按标准表与 JSON 的亮出方式和角色数上限结算。见[司马懿逐将页](../../../rules/generals/jin009-simayi.md)。
- 〖恤下〗须交给两张牌后再摸牌，〖柔克〗须实际改为冰【杀】才有后续。时机和“然后”的执行条件见[公共约定](../../../rules/general-principles.md#易读描述的时机与然后)。
- 〖顺流〗的受伤者若仍横置，在受伤者与横置角色两部分各弃一张。〖扼绝〗在武将牌上失去的技能随牌交换，外部来源按各自的授予规则处理。

<a id="jin-standard"></a>
## 晋势力标准包最终验收（2026-11-16）

覆盖 15 张武将牌的 29 条天生技能记录及腹心死士、文虎。〖应期〗与魏势力共用实现。

```text
python scripts/test.py --timeout 240
Ran 831 tests in 158.697 seconds, 831 successes, 0 failures
exit 0
python scripts/check_lua.py
366 Lua files OK, exit 0
python scripts/build_release.py
Built .dev/dist/qiao.zip
```

八套新增晋专项共65项纳入默认套件，公共转换额外加入暗卧龙回归。默认全量输出 `.dev/logs/jin_full_final.log`；保留原生 Distance malfunction 警告，无critical Lua错误或失败断言。安装包包含五个新增正式模式规则、共享辅助及技能接线，无测试、脚本或本体开发补丁。文档本地链接和差异格式检查通过。

真实客户端点击、多人联网／重连及干净本体安装尚待人工验收。

<a id="jin001_simayan"></a>
### jin001_simayan.lua

[司马炎原生回归](../../../../tests/jin001_simayan.lua) 17/17 通过，覆盖〖垂统〗和〖兴图〗。

<a id="jin-basic"></a>
### jin_basic.lua

JIN011 果毅、JIN012 慈威/弘训、JIN014 膂力/夺气的定向套件。19/19 通过；膂力在 `fk.Damage`（造成伤害后）读取、两项合法选项的可执行性已修正。

<a id="jin-resources"></a>
### jin_resources.lua

JIN002 泰然/夷灭、JIN007 恤下、JIN008 宜室/识度及腹心死士的定向套件。最新实际执行：15/15（3.686 秒）。恤下真实“0 明置→发动后明置→交给两张→摸两张”现通过。〖泰然〗的后续在 `fk.TurnEnd` 逐条结算。

〖恤下〗的真实暗将用例使用按技能限定的回复，覆盖追加明置确认后实际交牌与摸牌。见 [jin_resources.lua](../../../../tests/jin_resources.lua)。

<a id="jin-deck"></a>
### jin_deck.lua

司马懿的〖权变〗与〖骤霆〗专项 3/3 通过，覆盖处理区只有一张可用牌。

<a id="jin-adaptation"></a>
### jin_adaptation.lua

〖通法〗、〖乘流〗与〖前驱〗共 5/5 通过，覆盖专属应变效果和共用应变流程。

<a id="jin-chain"></a>
### jin_chain.lua

JIN005 柔克/顺流、JIN013 克清、JIN014 文虎及真实冰属性重置的定向套件。2026-11-16 实际执行：

```text
python scripts/test.py --file tests/jin_chain.lua --timeout 180
Ran 6 tests in 1.448 seconds, 6 successes, 0 failures
```

覆盖柔克改冰杀与失技后本次后续、顺流受伤者与横置者弃牌、克清失技持续/来源不再存活、文虎整区一次弃置与决斗目标上限、冰杀伤害重置横置受伤者。冰属性在正式 `pkg/ziqiao_cards/init.lua` 按锁定参考 `variation_cards/init.lua` 注册（引擎默认 `can_chain = true`），用例用真实冰杀伤害观察重置。克清真实 `killPlayer` 因夹具先触发游戏结束，死亡用例改用真实 `dead` 状态后继续真实用牌；`fk.Death` 清理链路仍待独立夹具或人工复核，客户端/联网重连未验。

<a id="jin-information"></a>
### jin_information.lua

〖昭然〗与〖识人〗专项 2/2 通过。

<a id="jin-reactive"></a>
### jin_reactive.lua

JIN003 挟征、JIN004 悖弑的定向套件。最新实际执行：6/6（1.465 秒）通过。挟征已改为 `C.explicit({ other_roles = true })`、移除默认攻击距离并固定实际目标；悖弑改为本次 `use.extra_data` token `{ actor, source, damaged }`，核对 `data.card == use.card`，只记录对原来源的伤害，并新增远距离反制、原来源/非原来源分支。

<a id="jin-sources"></a>
### jin_sources.lua

JIN010 扼绝/伤逝、JIN016 复礼/风物的定向套件。扼绝已用真实 `Exchange.exchange` 验证保留失技及外部来源不随牌移动；风物已用真实 `ClientPlayer` 与四花色验证；复礼的独立 `jin_sources_rule` 已正式 mode 接线。Issue #32 后定向 11/11（5.889 秒）。伤逝覆盖结束阶段选择、拒绝零材料、潜袭禁止手牌材料，以及以合法材料实际使用冰【杀】。

### 晋包的可见性与响应回归

- 〖昭然〗对适用的手牌返回 `true`，其余返回 `nil`，让〖西园军〗等可见性来源继续判断。
- 响应用例使用固定双将。暗置卧龙可先用〖八阵〗消费同一份回复，回归覆盖放弃〖八阵〗后再将【桃】当【闪】打出。见 [only_as.lua](../../../../tests/only_as.lua)。
- 〖挟征〗罚则分别观察取得【桃】、返牌数量、实际返还【闪】和两张牌的最终归属。

## 测试故障的可复用根因

<a id="持重夹具根因"></a>
### 持重夹具根因（wei_support.lua:115）

引擎 `getGeneralMaxHp()` 优先读取国战武将标记。替换测试双将后须同步 `__heg_general`／`__heg_deputy`，再重算 `maxHp/hp`。旧夹具残留随机初始双将，造成〖持重〗的选牌数量随初始体力波动。[现行交牌数量](../../../rules/generals/wei003-xiahoudun.md#持重)以 #25 裁定为准。


<a id="设变巧变超时根因"></a>
### 设变／巧变 90s 超时根因

LuaUnit 深比较 `ServerPlayer` 对象时会遍历循环引用，应用角色 ID 核对牌的归属。移牌原生回包格式为 `{ cardId = <牌 id>, pos = cardsPosition[下标] }`。

<a id="魏包白板夹具"></a>
### 魏包白板夹具根因

`wei_active.lua` 使用白板双将，明确设置武将标记、势力、体力、当前角色及出牌阶段。需要验证嵌套【杀】时，固定双将可隔离无关插入的技能询问。

<a id="牛金奖励根因"></a>
### 牛金 `expected 3 actual 25` 根因

房间级 global refresh 会按每名角色回调，`can_refresh` 未限定 `player == data.killer`，8 人各触发一次 3 张（24），再加正常国战击杀奖励 1 张，合计 25。已限定 `player == killer` 且存活；测试新增 `AfterCardsMove` 只读探针按 `move.skillName == NJ` 统计恰好一次、恰好 3 张，并断言总手牌 = 正常奖励 1 + 牛金 3。

<a id="shu-standard"></a>
## 蜀势力标准包（2026-11-15）


| 专项 | 最终项数 | 核心证据 |
| --- | --- | --- |
| `shu_conversion.lua` | 22 | 仁德实际用杀次数、武圣、咆哮全回合历史、龙胆、集智、连环使用／重铸、八阵明暗与正式防具、火计、享乐 |
| `shu_effects.lua` | 10 | 突阵实际抵消者、藏机移动前防止、烈勇失技持续、狂骨击杀收益、看破闪及无懈抵消、淑慎与神智 |
| `shu_phases.lua` | 4 | 观星后续、正式主将空城、真实濒死涅槃、放权跳阶段及失技后额外回合 |
| `shu_savage.lua` | 4 | 祸首来源、再起全场红牌计数、巨象整次取牌、烈刃拼点 |
| `shu_tieqi.lua` | 3 | 按位置失效、暗副将与后续明置、判定花色手牌全部弃置／不能响应 |
| `shu_retinues.lua` | 7 | 周仓实牌用杀和范围方向、整组转化素材、白马使用／打出闪、西凉实际用杀与目标自弃、象兵两条主要流程 |

`python scripts/test.py --timeout 180` 全量 713/713 通过，覆盖六个蜀包专项和共享目标机制。Lua 语法检查通过。

安装包包含技能、重铸辅助、模式及共享目标接线。15 个蜀区主称号与 26 条卡面技能描述均与 JSON 标准版一致。

回归覆盖的结算边界包括：仁德选择窗口的次数参数须进入执行复核；咆哮不能只累计得技后的计次杀；享乐保留使用者自行弃牌；突阵不能读取响应牌当前持有者猜抵消者；烈勇的本次杀加成失技后仍生效；祸首／巨象的免疫须检查技能归属；祸首不改变用牌者；周仓执行时必须沿用显式目标策略；象兵火伤生成的杀不豁免其杀后南蛮条款；周仓与巨象处理对应的全部实体牌。

请求辅助按技能限定回复，避免影响其他技能的顺序。涉及放权等额外回合的角色身份断言比较角色 ID。

未完成真实客户端点击、多人联网／重连、干净本体安装人工验收。复杂插入移牌、多重抵消及多来源组合未穷举；自动化通过不扩展为这些结论。

<a id="qun-standard"></a>
## 群势力标准包（2026-11-15）

客户端技能按钮验收：除疠、乱武、狂斧、祸水、倾城、骁逆不再在客户端读取 `player.room`。`tests/qun_basic.lua` 使用真实 `ClientPlayer`、配套房间与独立牌区，走 `ReqPlayCard.setup`／`skillButtonValidity`；覆盖六技能合法场景、除疠无牌／无候选／次数耗尽、倾城性别筛选及狂斧／骁逆全体目标被禁止的禁用场景。服务端目标策略与执行前复核保留。

```text
python scripts/test.py --file tests/qun_basic.lua --timeout 90
Ran 15 tests in 3.697 seconds, 15 successes, 0 failures
python scripts/test.py --timeout 240
Ran 764 tests in 140.766 seconds, 764 successes, 0 failures
python scripts/check_lua.py
exit 0
python scripts/build_release.py
Built .dev/dist/qiao.zip
```

已核对安装包包含正式技能与模式接线。全量输出见本地 `.dev/logs/qun_client_full.log`，其中有原生 Distance malfunction 警告。客户端点击、联网／重连与干净本体安装尚待人工验收。

覆盖 15 张武将牌的 27 条技能记录及黄巾雷使。〖马术〗共用蜀马超的实现，并州狼骑和西凉精骑沿用公共入口。

有复用价值的故障与修复：

- 济世救活后不交换：引擎回复至 1 点体力时立即清除 `dying`，`after_use` 再据此记录会漏掉已救活者。现于 `CardUsing`、回复生效前记录本次濒死来源；救活和未救活两条真实路径均覆盖。
- 房间事实维护进入技能发动流程会扰动其他技能的触发顺序／测试回复；`global=true` 还会使监听加入所有模式。祸水状态维护改为只由汉晋模式安装的 refresh；黄巾伤害事实记录同样仅由模式安装。
- 断肠不得把普通明置中缺失的技能自动补回。仅在本角色至少一张将牌有断肠记录时，恢复仍有效的共享同名来源；永久失技记录覆盖整张将牌，主副位置变化不刷新。
- 乱击房间监听原先对每名角色重复询问，单个同意回复会掩盖后续重复。按 `target == player` 限一次，并用始终同意的请求辅助断言询问次数为 1。
- 测试探针应直接或必然执行，并限定同一事件只记录一次；`AskForChoices` 使用选项表回复。效果中用杀不占通常用杀次数，应观察真实 `CardUsing` 与实体牌移动。
自动记账即使写为 `on_trigger`，无条件加入触发池仍可能扰动承诏、兴图、不屈的选择；濒死序号、完杀清理和乱击花色清理均改为 refresh，只在本次确有济世记录时触发交换。无记录时不生成新的发动选项。


<a id="兵情篇矢包首批验证2026-11-27"></a>
## 兵情篇矢包验收（2026-11-27）

[矢包原生专项](../../../../tests/shi_vector.lua)共 26 项，全部通过。覆盖客将势力与珠联、移将与暗置、跨角色响应、临时授技及袁隗【唆令】连续使用转化的属性【杀】。

另测三项交互。蔡夫人遇到仅有受保护宝物的君孙权时正常摸牌；袁隗交出黑牌后，只改变收牌人原手牌颜色，两次均收到相同的公开读条；成济＆成倅的【借刀杀人】使用普通牌的次目标候选。

以主线 1b137f2 为基线，默认原生全量 1,508/1,508 通过，包含已经合入主线的【三陈】暗置重连用例。

<a id="阵包与势包分批验证"></a>
## 阵包与势包集成验证

默认套件覆盖 24 张普通武将牌、两张君主牌、翼从实例和归属、武将牌来源、武将交换及统领公共规则。正式登记用例启用六势力。〖暴凌〗验证旧武将牌移除和实际关联结算。

默认验收 `python scripts/test.py --timeout 480`，979/979 通过。输出见 `.dev/ascension-fix-full.log`，仍含原生 Distance malfunction 警告。Lua 语法检查通过。

〖挑衅〗的 AI 回归覆盖按卡名派生原生 pattern，客户端以 `exclusive_targets` 限定姜维，服务端按 `fixed_targets` 复核，以及取消后实际弃牌。相应默认全量 982/982 通过。

2026-11-17 的君主交付通过默认套件 1020/1020，覆盖四位君主、双坐骑及诏书锦囊的取得与使用记录。[势力锦囊的牌面效果](../card-deck.md#势力锦囊)另有独立交付。最新结果见[开发状态](../../status.md#当前验收基线)。

<a id="兵情篇弩包首批验证2026-11-27"></a>
## 兵情篇弩包验收（2026-11-27）

[弩包原生专项](../../../../tests/nu_generals.lua)共 46 项，全部通过。覆盖【越险】对原手牌和【八卦阵】的限制、实体「饵」和【积弩】随将交换、两份翼从的独立消耗、【司镇】与【督锐】的回合结算，以及【擐甲】借双栏坐骑后按两栏归还。【拔驾】另测多张「舆」分别维系、暗置或失技时保留状态、暗置副将接受或拒绝亮将、同批失去及阶段外失去。见[杨奉＆韩暹逐将页](../../../rules/generals/han043-yangfeng-hanxian.md)。

【解烦卫】按技能本身的使用限制列出可复原项。覆测君刘备【激诏】、君司马炎【鼎沸】实际再次发动，以及两份已消耗翼从先后获赠复原。两张【杀】嵌套时，【虎豹骑】追击先使用且最终只有一个目标的那张。孟观用【丈八蛇矛】转化扣置牌，两种选牌顺序均不触发【积弩】判定。

与君孙权同场时，公开【聚宝】排除不能取走和不能被替换的宝物。用李秀【替军】验证正常置入、拦下新装备和拦下旧装备三种结果，同时断言实际牌区与阶段。

弩包集成版原生全量 1,549/1,549 通过，包含弩包专项 46/46。与权包 #75 集成的联合专项为 73/73，覆盖张嶷与王平都以【杀】统领【无当飞军】。

## 君主与关联机制复核

PR #47 使用 FreeKill 0.5.25，四位君主及关联专项 86/86 通过，包含混合同批弃牌的两种顺序、〖弘法〗恢复后的用牌与响应、〖转蓬〗正反向支付及伤害牌是否对刘协无效。全量结果与环境差异见[开发状态](../../status.md)。
