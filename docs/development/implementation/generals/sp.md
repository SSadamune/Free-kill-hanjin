# SP 武将

SP 武将统一登记在正式扩展包 [`ziqiao_sp`](../../../../pkg/ziqiao_sp/init.lua)（分包名「SP」），实体卡角标分为「分璧」「稗说」「别册」「总集」「樽酒」五类。规则图纸依据 PR #106（提交 `755dfb60`，`docs/rules/sp-generals.md` 及对应逐将页）。

当前已完成**第 01–08 批**（60 将，107 项牌面技能，3 条统领来源与 1 项新翼从「白毦兵」，其中赵忠〖祸众〗复用兵情篇发包、郭氾〖凶算〗复用变包李傕既有实现）：

| 编号 | 武将 | 角标 | 技能 |
| --- | --- | --- | --- |
| HAN040 | [何皇后](sp/han040.md) | 总集 | [鸩毒](sp/han040.md#han040-1)、[戚乱](sp/han040.md#han040-2) |
| QUN019 | [华雄](sp/qun019.md) | 总集 | [势斩](sp/qun019.md#qun019-1)、[耀武](sp/qun019.md#qun019-2) |
| HAN034 | [赵忠](sp/han034.md) | 总集 | [祸众](sp/han034.md#han034-1)（复用[`ziqiao__skill_han034_1`](../../../../pkg/ziqiao_bingqing/skills/skill_han034_1.lua)） |
| WU061 | [凌操](sp/wu061.md) | 总集 | [独进](sp/wu061.md#wu061-1) |
| SHU027 | [廖化](sp/shu027.md) | 总集 | [当先](sp/shu027.md#shu027-1) |
| SHU060 | [李丰](sp/shu060.md) | 总集 | [屯储](sp/shu060.md#shu060-1)、[输粮](sp/shu060.md#shu060-2) |
| WU041 | [祖茂](sp/wu041.md) | 总集 | [引兵](sp/wu041.md#wu041-1) |
| WU031 | [朱然](sp/wu031.md) | 别册 | [胆守](sp/wu031.md#wu031-1) |
| WU015B | [张纮](sp/wu015b.md) | 分璧 | [说善](sp/wu015b.md#wu015b-1)、[柔服](sp/wu015b.md#wu015b-2) |
| WEI021A | [崔琰](sp/wei021a.md) | 分璧 | [雅俊](sp/wei021a.md#wei021a-1)、[代行](sp/wei021a.md#wei021a-2) |
| HAN028 | [许劭](sp/han028.md) | 别册 | [月评](sp/han028.md#han028-1)、[声威](sp/han028.md#han028-2) |
| SHU050 | [孙乾](sp/shu050.md) | 樽酒 | [说盟](sp/shu050.md#shu050-1)、[谦雅](sp/shu050.md#shu050-2) |
| WEI075 | [蒋干](sp/wei075.md) | 总集 | [盗书](sp/wei075.md#wei075-1)、[戴罪](sp/wei075.md#wei075-2) |
| JIN025 | [石崇](sp/jin025.md) | 樽酒 | [亿亿](sp/jin025.md#jin025-1) |
| HAN035 | [孔融](sp/han035.md) | 总集 | [名士](sp/han035.md#han035-1)、[礼让](sp/han035.md#han035-2) |
| JIN019 | [荀顗](sp/jin019.md) | 总集 | [明礼](sp/jin019.md#jin019-1)、[虚仪](sp/jin019.md#jin019-2) |
| HAN088 | [刘曦](sp/han088.md) | 稗说 | [待旦](sp/han088.md#han088-1)、[夙兴](sp/han088.md#han088-2) |
| WEI070 | [曹婴](sp/wei070.md) | 稗说 | [伏间](sp/wei070.md#wei070-1)、[凌人](sp/wei070.md#wei070-2) |
| JIN088 | [司马萱](sp/jin088.md) | 稗说 | [齐眉](sp/jin088.md#jin088-1)、[快剑](sp/jin088.md#jin088-2) |
| JIN035 | [任恺](sp/jin035.md) | 樽酒 | [勤恪](sp/jin035.md#jin035-1)、[朋争](sp/jin035.md#jin035-2) |
| WU088 | [周夷](sp/wu088.md) | 稗说 | [逐寇](sp/wu088.md#wu088-1)、[断念](sp/wu088.md#wu088-2)、[兴火](sp/wu088.md#wu088-3) |
| JIN044 | [裴秀](sp/jin044.md) | 别册 | [图国](sp/jin044.md#jin044-1)、[通形](sp/jin044.md#jin044-2) |
| WEI094 | [王凌](sp/wei094.md) | 别册 | [秘备](sp/wei094.md#wei094-1) |
| JIN043 | [邓艾](sp/jin043.md) | 总集 | [屯田](sp/jin043.md#jin043-1)、[急袭](sp/jin043.md#jin043-2)、[资粮](sp/jin043.md#jin043-3) |
| SHU039 | [关银屏](sp/shu039.md) | 别册 | [血祭](sp/shu039.md#shu039-1)、[共愤](sp/shu039.md#shu039-2) |
| SHU042 | [张星彩](sp/shu042.md) | 别册 | [掠阵](sp/shu042.md#shu042-1)、[翊善](sp/shu042.md#shu042-2) |
| JIN022A | [胡烈](sp/jin022a.md) | 分璧 | [弭乱](sp/jin022a.md#jin022a-1)、[惠化](sp/jin022a.md#jin022a-2) |
| JIN046 | [唐彬](sp/jin046.md) | 别册 | [阙足](sp/jin046.md#jin046-1)、[襄北](sp/jin046.md#jin046-2) |
| WEI163 | [夏侯尚](sp/wei163.md) | 总集 | [探锋](sp/wei163.md#wei163-1) |
| WU052 | [严畯](sp/wu052.md) | 总集 | [观潮](sp/wu052.md#wu052-1)、[逊贤](sp/wu052.md#wu052-2) |
| WEI042 | [杨修](sp/wei042.md) | 总集 | [揣合](sp/wei042.md#wei042-1)、[鸡肋](sp/wei042.md#wei042-2) |
| WEI043 | [陈琳](sp/wei043.md) | 樽酒 | [臧否](sp/wei043.md#wei043-1)、[刀笔](sp/wei043.md#wei043-2) |
| QUN022B | [郭氾](sp/qun022b.md) | 分璧 | [凶算](sp/qun022b.md#qun022b-1)（复用[`ziqiao__skill_qun022a_1`](../../../../pkg/ziqiao_generals/skills/skill_qun022a_1.lua)）、[伺盗](sp/qun022b.md#qun022b-2) · 统领：飞熊军｜火攻 |
| SHU067 | [陈到](sp/shu067.md) | 总集 | [往烈](sp/shu067.md#shu067-1) · 统领：[白毦兵](sp/shu067.md#shu067-baierbing)｜杀/闪 |
| QUN209 | [木鹿大王](sp/qun209.md) | 总集 | [驭兽](sp/qun209.md#qun209-1)、[凶铃](sp/qun209.md#qun209-2) · 统领：象兵｜调虎离山 |
| QUN047 | [兀突骨](sp/qun047.md) | 樽酒 | [蛮甲](sp/qun047.md#qun047-1) |
| WU037 | [朱治](sp/wu037.md) | 别册 | [安国](sp/wu037.md#wu037-1) |
| SHU018A | [蒋琬](sp/shu018a.md) | 分璧 | [备武](sp/shu018a.md#shu018a-1)、[留驻](sp/shu018a.md#shu018a-2) |
| QUN058 | [卑弥呼](sp/qun058.md) | 总集 | [远域](sp/qun058.md#qun058-1)、[鬼术](sp/qun058.md#qun058-2) |
| HAN016B | [骆俊](sp/han016b.md) | 分璧 | [悯泽](sp/han016b.md#han016b-1)、[皆兵](sp/han016b.md#han016b-2) |
| HAN029 | [吴匡](sp/han029.md) | 总集 | [卫宫](sp/han029.md#han029-1)、[联诛](sp/han029.md#han029-2) |
| HAN056 | [笮融](sp/han056.md) | 别册 | [浴佛](sp/han056.md#han056-1) |
| QUN089 | [吕玲绮](sp/qun089.md) | 稗说 | [戟舞](sp/qun089.md#qun089-1)、[虓姬](sp/qun089.md#qun089-2) |
| JIN033 | [司马伷](sp/jin033.md) | 总集 | [避锋](sp/jin033.md#jin033-1)、[宿望](sp/jin033.md#jin033-2) |
| QUN174 | [张燕](sp/qun174.md) | 别册 | [轻劫](sp/qun174.md#qun174-1) |
| WU054 | [张温](sp/wu054.md) | 樽酒 | [合异](sp/wu054.md#wu054-1)、[颂章](sp/wu054.md#wu054-2) |
| WEI085 | [田豫](sp/wei085.md) | 总集 | [扫狄](sp/wei085.md#wei085-1)、[圆阵](sp/wei085.md#wei085-2) |
| WEI067 | [郝昭](sp/wei067.md) | 樽酒 | [屹筑](sp/wei067.md#wei067-1)、[冲轭](sp/wei067.md#wei067-2) |
| QUN063 | [审配](sp/qun063.md) | 樽酒 | [度策](sp/qun063.md#qun063-1)、[率然](sp/qun063.md#qun063-2) |
| HAN070 | [桥瑁](sp/han070.md) | 樽酒 | [盼义](sp/han070.md#han070-1)、[连屯](sp/han070.md#han070-2) |
| WEI068 | [毌丘俭](sp/wei068.md) | 别册 | [征荣](sp/wei068.md#wei068-1)、[鸿举](sp/wei068.md#wei068-2) |
| QUN094 | [刘璋](sp/qun094.md) | 别册 | [偏黯](sp/qun094.md#qun094-1)、[徇仁](sp/qun094.md#qun094-2) |
| HAN050 | [傅燮](sp/han050.md) | 樽酒 | [灼峙](sp/han050.md#han050-1)、[壮节](sp/han050.md#han050-2) |
| SHUXXX | [夏侯岚](sp/shuxxx.md) | 稗说 | [岚切](sp/shuxxx.md#shuxxx-1)、[金契](sp/shuxxx.md#shuxxx-2) |
| WU078 | [陆郁生](sp/wu078.md) | 总集 | [润微](sp/wu078.md#wu078-1)、[霜怀](sp/wu078.md#wu078-2) |
| JIN058 | [柏灵筠](sp/jin058.md) | 总集 | [黠策](sp/jin058.md#jin058-1)、[离梦](sp/jin058.md#jin058-2) |
| QUN234 | [刘夫人](sp/qun234.md) | 总集 | [追妒](sp/qun234.md#qun234-1)、[示恭](sp/qun234.md#qun234-2) |
| SHU085B | [傅佥](sp/shu085b.md) | 樽酒 | [绝途](sp/shu085b.md#shu085b-1) |
| SHU068 | [诸葛瞻](sp/shu068.md) | 总集 | [蒙荫](sp/shu068.md#shu068-1)、[罪论](sp/shu068.md#shu068-2) |
| WU035 | [全琮](sp/wu035.md) | 樽酒 | [养名](sp/wu035.md#wu035-1) |

## 分包公共接线

- **同时触发的技能名称**。原生发动顺序选择框按触发效果 ID 查译名，原先 SP 房间效果共用内部名 `ziqiao__sp_rules`。[SP 房间规则](../../../../pkg/ziqiao_sp/skills/sp_rules.lua)通过 [`addNamedTrigger`](../../../../pkg/ziqiao_mode/rules/trigger_selection.lua)逐项登记来源技能名。〖凌人〗与〖兴火〗合并计算的同一个触发项显示「伤害加成」。[回归测试](../../../../tests/sp_batch04.lua)检查每项译名，并在〖观潮〗期间使用第二张【杀】，核对〖观潮〗和〖咆哮〗的选项、回复及摸牌数。
- **包登记与白名单**：根目录 [`init.lua`](../../../../init.lua) 加载 `packages.ziqiao_hanjin.pkg.ziqiao_sp`，[`pkg/ziqiao_mode/mode.lua`](../../../../pkg/ziqiao_mode/mode.lua) 将 `ziqiao_sp` 纳入模式白名单，并在对局开局安装首次明置追踪器和模式级规则技能 `ziqiao__sp_rules`。该技能的监听与状态效果随汉晋房间注册，标准身份房不会登记 SP 用牌次数。
- **公共辅助**：[`pkg/ziqiao_sp/common.lua`](../../../../pkg/ziqiao_sp/common.lua) 提供按房间隔离的武将牌首次明置窗口 `firstReveal`（在 `fk.GeneralShown` 溢出转野后锁定资格、在 `fk.GeneralRevealed` 以优先级 1 先于天然阴阳鱼消费一次）、装备区实体牌副类别计数 `equipSubtypeCount`（双副类别坐骑同时计入进攻与防御坐骑）、`<孤军>` 复用查询 `isGujun`（转调 `adaptation.lua`）、在场查询 `present`（转调 `removed_targets.lua`）、桥瑁〖连屯〗汉晋阵法队列／围攻双端适配 `installArrayRules` 与阵法人数计算 `liantunArraySize`、郝昭〖冲轭〗判定 `chongeActiveFor`、统一本回合移出游戏 `removePlayerThisTurn`（遵循汉晋 FAQ 防止当前回合与濒死角色移出）、势力计数 `factionCount`、陆郁生〖霜怀〗失去最后一枚国战标记监听 `installHegMarkHooks` 与〖润微〗授权同步 `syncRunwei`／`clearRunweiFromOwner`、柏灵筠〖离梦〗同势力互珠联判定 `areLimengPair`；各全局同步辅助内置无对应武将／标记时的短路跳过以降低非 SP 对局开销。
- **模式级监听与状态栏**：[`pkg/ziqiao_sp/skills/sp_rules.lua`](../../../../pkg/ziqiao_sp/skills/sp_rules.lua) 统一维护每回合失牌计次、每回合用牌计次（陈到〖往烈〗）、本回合置入装备区记录（蒋琬〖备武〗）、本回合置入弃牌堆类别计数（吴匡〖卫宫〗）、本回合目标与受伤记录（司马伷〖宿望〗）、崔琰〖代行〗动态独立来源〖奸雄〗、许劭〖月评〗下轮额定回合重排、孙乾〖谦雅〗无效与下回合清除、荀顗〖虚仪〗本轮首次同势力受伤记录、刘曦〖待旦〗/〖夙兴〗花色与同势力附着技同步、骆俊〖皆兵〗同势力附着技与无距离【杀】同步、曹婴〖凌人〗单目标加伤、司马萱〖齐眉〗配对触发与〖快剑〗阶段末后效、任恺〖勤恪〗手牌上限、周夷〖兴火〗持久火伤、裴秀〖通形〗减距、王凌〖秘备〗实体牌加结算、关银屏〖共愤〗同步、张星彩〖掠阵〗首杀计次与弃基本响应、胡烈〖惠化〗目标记录、唐彬〖襄北〗替换摸牌、夏侯尚〖探锋〗多展示与禁牌、严畯〖观潮〗与杨修〖鸡肋〗及陈到〖往烈〗房间级禁牌（通过 `SP.PROHIBIT_SOURCES` 映射准确来源水印）、木鹿大王〖凶铃〗火伤与南蛮首伤摸牌、兀突骨〖蛮甲〗与朱治〖安国〗视为装备技能／攻击范围／次数／上限同步、吕玲绮〖戟舞〗其余目标代打【闪】、司马伷〖避锋〗响应追踪与结算后摸牌／失体力、张燕〖轻劫〗单目标取牌后效、郝昭〖冲轭〗跳过弃牌阶段、桥瑁〖盼义〗目标指定计数与〖连屯〗手牌上限／小势力攻击范围加成、毌丘俭〖鸿举〗`BeforeCardUseEffect` 自定义结算顺序与抵消移出、傅燮〖壮节〗自身阵亡兜底、夏侯岚〖岚切〗本轮失效、柏灵筠〖黠策〗出【杀】次数扣减、诸葛瞻〖罪论〗目标集合记录与全琮〖养名〗【以逸待劳】跨上限中止结算及阶段；[`pkg/ziqiao_mode/rules/pair_hp.lua`](../../../../pkg/ziqiao_mode/rules/pair_hp.lua)、[`pkg/ziqiao_mode/rules/selection.lua`](../../../../pkg/ziqiao_mode/rules/selection.lua) 与 [`SelectionAscensionBadges.qml`](../../../../pkg/ziqiao_mode/qml/SelectionAscensionBadges.qml) 接入夏侯岚〖金契〗女性配将 `☯️+2` 与「可金契」／五鱼预览；[`pkg/ziqiao_mode/rules/array_summon.lua`](../../../../pkg/ziqiao_mode/rules/array_summon.lua) 接入田豫〖圆阵〗、郝昭〖冲轭〗、审配〖率然〗队列阵法召唤；[`pkg/ziqiao_mode/skills/ziqiao_alliance.lua`](../../../../pkg/ziqiao_mode/skills/ziqiao_alliance.lua) 与 [`pkg/ziqiao_mode/client.lua`](../../../../pkg/ziqiao_mode/client.lua) 接入张温〖颂章〗红色手牌视为有合纵标记（含客户端牌面「合纵」显示）、异势力多摸一张。〖合异〗的借用次数由公共主动技和武将牌发动账本结算；[`pkg/ziqiao_mode/rules/commander_retinue.lua`](../../../../pkg/ziqiao_mode/rules/commander_retinue.lua) 扩展多牌统领支持（陈到「杀/闪」），并在 [`pkg/ziqiao_sp/init.lua`](../../../../pkg/ziqiao_sp/init.lua) 登记新翼从白毦兵与 3 条 SP 统领来源；[`pkg/ziqiao_mode/rules/adaptation.lua`](../../../../pkg/ziqiao_mode/rules/adaptation.lua) 接入关银屏〖共愤〗残躯判定、唐彬〖阙足〗富甲／空巢触发与张星彩〖掠阵〗`discard_basic_to_respond` 效果；[`pkg/ziqiao_mode/skill_status.lua`](../../../../pkg/ziqiao_mode/skill_status.lua) 接入「雅俊」「谦雅」「戈」「夙兴」「齐眉」「快剑」「勤恪」「兴火」「共愤」「观潮」「鸡肋」「往烈」「凶铃」「安国」「冲轭」「连屯」「润微」与〖逐寇〗用牌计数。
- **素材与界面**：第 01–08 批全部 60 张普通立绘、1 张新翼从立绘（白毦兵）与 27 张客将立绘（合计 88 张）已由 `ziqiao__` 迁名为 `ziqiao_heg__`。[`pkg/ziqiao_sp/init.lua`](../../../../pkg/ziqiao_sp/init.lua) 支持 `guestCompanions` 客将珠联（孔融↔太史慈、周夷↔赵云、陈琳↔张纮、木鹿大王↔孟获、兀突骨↔孟获）与 `mainHpAdjust`/`deputyHpAdjust` 配将体力修正（晋邓艾主将 `☯️-1`），[`skill_source_labels.lua`](../../../../pkg/ziqiao_mode/rules/skill_source_labels.lua) 对相关技能的尖括号应变标记做富文本转义并接入 `SP.PROHIBIT_SOURCES`。

## 验证与未完成项

- **机器人策略**。主动技、触发询问、转化、授权和翼从按本次原生请求处理。面对他人的持续状态时，伤害、防具和响应估算读取公开状态。SP 统领能力继续使用公共的来源和移将取舍。参见[SP 分包的策略覆盖](../robot-ai.md#sp-分包的策略覆盖)与[原生机器人场景](../../../../tests/robot_sp.lua)。

- **唐彬出【杀】回归**。确认出牌是超限雷【杀】唯一的〖阙足〗发动确认。普通次数或目标修正能独立放行时，仍由唐彬选择。SP 交互专项 26/26 通过，包含〖拨律〗改为残躯后的三种用牌路径。[唐彬裁定与实现](sp/jin046.md#jin046-1)
- **PR #118 验收**。SP 组 93/93，17 个默认组 2,362/2,362，覆盖技能确认、暗将预亮、换将归属、代弃、移牌、武将牌来源和模式监听范围。冒烟 4/4，1,215 个 Lua 文件通过语法检查，安装包 1,741 个文件与源码逐字节一致。[PR #118](https://github.com/SSadamune/Free-kill-hanjin/pull/118) · [SP 交互回归](../../../../tests/sp_skill_interactions.lua)
- **未完成与待审项**：李丰〖屯储〗与陈到〖往烈〗的牌面禁用提示沿用「屯储禁使用」「往烈禁使用」。与图纸文字「不能使用」的差异待复检。张温〖合异〗界面沿用 PR #106 暂定选单。真人客户端图鉴、立绘与联机重连验收见[开发状态](../../status.md#当前验收基线)。
