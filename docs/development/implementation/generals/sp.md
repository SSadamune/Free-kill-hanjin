# SP 武将

SP 武将统一登记在正式扩展包 [`qiao_sp`](../../../../pkg/qiao_sp/init.lua)（分包名「SP」），实体卡角标分为「分璧」「稗说」「别册」「总集」「樽酒」五类。规则图纸依据 PR #106（提交 `755dfb60`，`docs/rules/sp-generals.md` 及对应逐将页）。

当前已完成**第 01 批**（8 将，11 项牌面技能，其中赵忠〖祸众〗复用兵情篇发包既有实现）：

| 编号 | 武将 | 角标 | 技能 |
| --- | --- | --- | --- |
| HAN040 | [何皇后](sp/han040.md) | 总集 | [鸩毒](sp/han040.md#han040-1)、[戚乱](sp/han040.md#han040-2) |
| QUN019 | [华雄](sp/qun019.md) | 总集 | [势斩](sp/qun019.md#qun019-1)、[耀武](sp/qun019.md#qun019-2) |
| HAN034 | [赵忠](sp/han034.md) | 总集 | [祸众](sp/han034.md#han034-1)（复用[`qiao__skill_han034_1`](../../../../pkg/qiao_bingqing/skills/skill_han034_1.lua)） |
| WU061 | [凌操](sp/wu061.md) | 总集 | [独进](sp/wu061.md#wu061-1) |
| SHU027 | [廖化](sp/shu027.md) | 总集 | [当先](sp/shu027.md#shu027-1) |
| SHU060 | [李丰](sp/shu060.md) | 总集 | [屯储](sp/shu060.md#shu060-1)、[输粮](sp/shu060.md#shu060-2) |
| WU041 | [祖茂](sp/wu041.md) | 总集 | [引兵](sp/wu041.md#wu041-1) |
| WU031 | [朱然](sp/wu031.md) | 别册 | [胆守](sp/wu031.md#wu031-1) |

## 分包公共接线

- **包登记与白名单**：根目录 [`init.lua`](../../../../init.lua) 加载 `packages.qiao.pkg.qiao_sp`，[`pkg/qiao_mode/mode.lua`](../../../../pkg/qiao_mode/mode.lua) 将 `qiao_sp` 纳入模式白名单，并在对局开局安装首次明置追踪器和模式级规则技能 `qiao__sp_rules`。
- **公共辅助**：[`pkg/qiao_sp/common.lua`](../../../../pkg/qiao_sp/common.lua) 提供按房间隔离的武将牌首次明置窗口 `firstReveal`（在 `fk.GeneralShown` 溢出转野后锁定资格、在 `fk.GeneralRevealed` 以优先级 1 先于天然阴阳鱼消费一次）、装备区实体牌副类别计数 `equipSubtypeCount`（双副类别坐骑同时计入进攻与防御坐骑）、`<孤军>` 复用查询 `isGujun`（转调 `adaptation.lua`）与在场查询 `present`（转调 `removed_targets.lua`）。
- **每回合失牌计次**：[`pkg/qiao_sp/skills/sp_rules.lua`](../../../../pkg/qiao_sp/skills/sp_rules.lua) 在 `fk.AfterCardsMove` 统计角色从手牌区／装备区移离的“失牌事件次数”并记于 `qiao_sp_lost_count-turn`，一次同时失去多张牌只计一次。
- **素材与界面**：本批 8 张普通立绘与 3 张客将立绘（华雄、廖化、祖茂）已由 `qiao__` 迁名为 `qiao_heg__`。[`skill_source_labels.lua`](../../../../pkg/qiao_mode/rules/skill_source_labels.lua) 对〖独进〗的 `<孤军>` 做富文本转义避免客户端吞字。

## 验证与未完成项

- 原生定向套件 [`tests/sp_batch01.lua`](../../../../tests/sp_batch01.lua)（`sp` 组，10/10）覆盖 8 将元数据／角标／珠联／客将、正式选将、客户端 `QiaoPlayCard` 查询、`LtkUI:getCardProhibitReason` 禁使用水印、明置顺序与全部 11 项技能结算；另同步跑通 `smoke`、`client`、`mode` 及涉及公共修改或珠联的 `fa_lords_wqj`、`zongheng_generals`、`nu_generals`。
- 专门的机器人策略扩展暂未新增（基本选牌、选人、响应与取消走原生请求）；李丰〖屯储〗牌面禁用提示沿用项目统一 `ProhibitSkill` 格式「屯储禁使用」（与图纸文字「屯储不能使用」的差异待复检确认）。真人客户端图鉴、立绘与联机重连验收见[开发状态](../../status.md#当前验收基线)。
