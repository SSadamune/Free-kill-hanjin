# 平行时空项目约定

- 项目方向见 `docs/vision.md`。`rulebook/` 是《汉晋规则集》工作底稿，已从外部《三国杀规则集》复制，待逐项改编；`docs/rules/` 是独立的项目设计与裁定规范，不等于正式规则集。当前按底稿中的基础条文和已确认的汉晋差异开发，规则差异与未决问题须标明，不由代码现状自动裁定。
- `assets/docs/规则向FAQ文件.md` 是用户提供的外部汉晋规则参考资料，与 `assets/docs/石激桑武将列表.json` 一样可作为汉晋原创规则的参考；保留来源，不随项目开发维护更新。采用的条目及项目裁定另记入 `docs/rules/` 和 `rulebook/`，不直接改写外部资料。
- 外部参考资料的统一登记见 `assets/README.md`，项目文档导航见 `docs/README.md`。《石激桑武将列表.json》和《药枫桑大合集337.csv》均为不随项目维护更新的外部参考；不要为标记来源而向 JSON／CSV 原始数据插入注释或额外记录。
- 所有武将技能、游戏卡牌和国战标记（含君主大旗）的玩家可见卡面描述，均使用对应汉晋参考资料的原文，包括石激桑 JSON、B 站专栏原文和卡牌图片的文字提取。仅在用户明确要求补充或修改时调整指定内容。结算细节与引擎实现说明写入项目文档，卡面、技能详情和选项中的牌面预览共用原文。缺少原文或来源有冲突时，注明缺口并向用户确认。详见[卡面描述与规范描述](docs/rulebook/normalized-descriptions.md)。
- 卡面写「扣置于武将牌上」时，牌背面朝上置于指定武将牌，默认仅该武将牌当前持有者可见牌面。交换武将牌后，权限随武将牌转移。卡面另有可见性规定时从其规定，详见[卡面描述中的置牌与可见性](docs/rulebook/normalized-descriptions.md#卡面描述中的置牌与可见性)。
- 文档标题和正文用“武将牌”指称该类牌，避免单独简写成“将牌”，以免“将”被误读为“把”。“主将牌”“副将牌”等含义明确的表述可照常使用。逐字引用保留原文。
- 项目文档和 PR 正文中的具名技能用〖〗，牌名用【】。装备牌及其装备技能同名时，按实际指代书写，例如“装备【飞龙夺凤】”和“发动装备技能〖飞龙夺凤〗”。逐字引用保留原文。
- 具体规则引用统一指向 `rulebook/` 的对应文章；`assets/docs/rules/` 保留为外部来源副本。技能描述按规则集定义的术语、逻辑结构、时机、消耗与效果解析，不凭日常自然语言猜测，不把已有明确定义的规则写成建议或重新请求裁定；处理具体技能时须查阅相关原文。项目已确认的设计差异依用户裁定与 `docs/rules/` 规范执行，须明确标注差异。
- 具体武将的结算细节与裁定统一放在 `docs/rules/generals/`，按武将编号一将一文件（如 `han001-liuxie.md`）；对应实现与测试依据放在 `docs/development/implementation/generals/`。公共项目规范由逐将文档引用，不重复另定；正式规范描述在 `rulebook/` 独立编纂。
- 国战流程的实现参考 `Qsgs-Fans/hegemony` 的 `new_heg_mode`；`hegemony`、`utility` 的版本固定在 `dependencies.lock.json`。不要直接修改 `.dev/` 中的上游依赖。
- 处理技能时需考虑主副将、明暗置、技能所属武将、势力及敌友关系；移除或替换武将时需处理国战关联结算。
- 汉晋原创规则：描述明确“武将获得技能”或“武将拥有技能”时，技能记在该武将牌上，按天生技能处理暗置、交换及移除；“角色／你获得技能”不自动附将。规则及来源边界见 `docs/rules/general-principles.md` 的“武将牌获得和拥有技能”。
- 实现前核对回调执行端、事件数据类型与当前锁定引擎接口；客户端计算不得依赖服务端私有字段。优先接入已有公共机制，明确用牌接口是只选择、返回待执行数据还是已执行，避免重复结算。早期验证与故障记录遵循 `docs/development/testing.md`。
- 用户直接报告 Bug、要求排查或修复故障，或提供待处理的 GitHub Issue 编号／链接时，自动按[Bug 处理工作流](docs/development/bug-workflow.md)进行分诊、定位、修复取舍、验收和必要的复盘。裸编号默认指本仓库。用户限定为解释或审阅时，遵照其指定范围，无需用户额外指定工作流或 skill。
- 用户要求 review、审阅或复检 GitHub PR，或要求向 PR 发审阅意见、回复或更新评论时，自动使用 [pr-review skill](.agents/skills/pr-review/SKILL.md)及[汉晋 PR 审阅约定](docs/development/pr-review-workflow.md)。不支持 skill 加载的 agent 可直接读取 `SKILL.md`。
- 统领与翼从的公共规则应集中实现。始终区分“统领能力”和“翼从效果”，提到其中一个概念时不得混用另一个概念；二者的效果、作用范围和生效时间分别遵循 `docs/rules/commander-retinue.md`。
- `ziqiao_heg_mode` 是独立模式，正式武将和卡牌须独立创建。所有锦囊牌、装备牌一律按[汉晋版](docs/rules/card-deck.md#6-卡牌版本与结算)实现。新月杀同名牌可作为接口和可复用逻辑的参考，效果、边界与客户端描述须符合汉晋规则；汉晋资料缺失或冲突时在审阅中直接向用户确认。上游内容与测试占位内容不得直接填入正式将池或牌堆。
- 势力禁选、跨局记录、野心家数量及装备/锦囊策略遵循 `docs/rules/faction-ban.md` 的 MUST 约束；实体规则可转换为等价程序流程。
- 应变实现遵循 `docs/rules/adaptation.md`，使用汉晋应变 API，并区分 `isAdaptationCard` 与 `Triggered` 事件。上游应变参考源码位于 `.dev/reference/gamemode`，版本登记在 `dependencies.lock.json`，仅供核对。
- 开发期间只做与本次修改相关的定向测试，纯文档核对内容、引用和链接。所有开发工作（含规则集、公共结算和跨模块改动）均按[测试范围](docs/development/testing.md#按改动选择测试)执行。仅在 PR 全部任务完成、准备请求审阅（Request review）时，才对最终版本运行全量测试，确认通过后再请求审阅。
- 国战技能测试加入默认国战套件。汉晋技能 `addTest` 回调仅在汉晋测试房间运行，`--skills` 使用官方默认房间，仅用于工具或上游测试验证。按[三层测试](docs/development/testing.md#三层测试)选择核心行为、公共机制回归和风险边界，按实际风险补用例。
- 已获授权时，每批通过定向验收即可提交、推送开发分支或现有 PR 的源分支。提交、推送、创建或更新 PR、合入联测分支均不单独触发全量测试。发布分支按[Bug 处理工作流](docs/development/bug-workflow.md#4-验收与结案)验收。
- 并行开发共享 `.dev/runtime` 时，须指定唯一测试执行者；其他批次不同时同步或启动该运行时。使用 `python scripts/test.py` 作为测试入口，具体调度、复用辅助与失败交回见 `docs/development/testing.md`。
- 内容开发的拆批、关键接口前置审阅和审阅意见闭合遵循 `docs/development/README.md`。实现记录随有效结论原位更新；PR 正文和项目文档统一按[记录粒度](docs/development/README.md#记录粒度)保留合入前后的变化与最终验收。
- `tests/support/ziqiao_content.lua` 为测试专用内容，不得发布。规则集[编纂进度](docs/rulebook/status.md)单独维护。实装与验证进度集中记录在 `docs/development/status.md`，接口及验收依据另见开发实现文档，对外说明须与当前实现一致。
- `docs/rules/`、`rulebook/` 与 `docs/rulebook/` 的规则类内容由负责规则判断与审阅的角色维护。委派执行者默认只读；需要修改时，须先说明具体文件、理由和拟议改动，经负责人审阅并明确允许后再修改。
- 需要 UI 素材时，先向用户说明需求并索取原材料，再按指示加工。从零生图或绘制素材须事先得到用户明确批准。
- 图片目录、命名及导入遵循 `docs/development/assets.md`。普通插画按武将程序 ID 原样保存，客将插画统一保存为 `image/generals/ziqiao_guest__<编号>.jpg`，个人头像、图鉴和对局共用这一份文件。客将图片 ID 不注册为武将。图鉴和对局通过统一状态判断调用引擎附加图片入口，不另建全量路径映射或构建改名。外部参考的 `heroes.json`（本仓库未收录）不作为正式编号、分包或构建的规范来源。
- 用户安装包使用 `python scripts/build_release.py` 构建，仅包含 `init.lua`、`pkg/`、`image/`、`audio/`。本体适配仅由开发脚本应用于本地运行环境，不得从扩展入口执行或打入用户安装包；仅开发环境生效的功能须在 README 中注明。
- 面向玩家的功能及交互默认须随正式扩展发布，不得用仅开发环境有效的补丁代替交付。涉及客户端注册或加载路径时，应验证安装包包含实现及接线，并检查不依赖开发环境改动。
- 提交前核对项目规范、正式规则底稿及开发状态的一致性；创建或更新 PR 时先读取 `.github/pull_request_template.md`，按最终范围填写。优先围绕可独立验收的目标拆分 PR，参考数据导入与临时诊断工具避免无关混入。

- 查证官方规则集、编写或审阅汉晋条文与规范描述、维护写法规范时，使用[汉晋规则集开发 skill](.agents/skills/hanjin-rulebook-development/SKILL.md)。[规则集开发文档](docs/rulebook/README.md)集中维护[写法规范](docs/rulebook/writing-guide.md)、编纂流程和复核记录。正式条文及随文编校依据保留在 `rulebook/`。涉及实现、交互或结算验证时，同时使用汉晋内容开发 skill。不支持 skill 加载的 agent 直接读取对应的 `SKILL.md`。
- 新增、修复或审阅汉晋武将技能、卡牌效果及相关交互时，使用[汉晋内容开发 skill](.agents/skills/hanjin-content-development/SKILL.md)。短指令中的“审阅”“实装”“安排 DSH 实装”按 skill 的默认流程执行，无须用户重复交代步骤；未指定委派时由当前 agent 完成，已有明确协作配置则遵循配置。纯条文编纂按规则集开发流程处理。纯格式或无关文档修改不必加载。
- 审阅、补充或修复机器人玩家或托管策略时，使用 [hanjin-robot-strategy skill](.agents/skills/hanjin-robot-strategy/SKILL.md)，沿真实请求核对候选、决策和回包。涉及游戏规则或公共结算时，同时沿用汉晋内容开发流程。
- 审阅中发现需要用户决定的问题，应在本轮直接提问。向开发者[询问机制细节](docs/development/README.md#向开发者询问机制细节)时，务必在问题中附上对应版本的卡面描述原文，再说明具体场景与分歧。收到答复后，将确认的结果及依据写入对应项目文档，并核对受影响的登记或规范。仅审阅或仅评论时，在交付中指出应写回的位置，由获授权的执行者更新。不把待裁定问题留到实装阶段。

- 配置、替换或导入项目图片与音效素材时，使用项目 skill `.agents/skills/hanjin-asset-development/SKILL.md`，并按 `docs/development/assets.md` 核对实际程序 ID、保存目录、命名与发布接线。

## 提交和 PR 标题格式

- 提交标题和 PR 标题统一使用 `类型: 中文标题`，简洁概括主要改动，例如 `fix: 修复护援拆牌界面的分区显示`。
- 按提交或 PR 的主要目的选择类型。功能用 `feature`，修复用 `fix`，文档用 `docs`，重构用 `refactor`，测试用 `test`，维护用 `chore`。
- 根据实际参与开发的模型，在提交消息末尾附上对应的合作编辑者署名，与正文之间留一个空行。多位合作编辑者各占一行，署名行之间不留空行，作为同一个连续的提交尾注段落：

  ```text
  Co-authored-by: Codex <codex@openai.com>
  Co-authored-by: DeepSeek <noreply@deepseek.com>
  ```
