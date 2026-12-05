# SP 武将

SP 武将统一登记在正式扩展包 [`qiao_sp`](../../../../pkg/qiao_sp/init.lua)（分包名「SP」），实体卡角标分为「分璧」「稗说」「别册」「总集」「樽酒」五类。规则图纸依据 PR #106（提交 `755dfb60`，`docs/rules/sp-generals.md` 及对应逐将页）。

当前已完成**第 01–02 批**（16 将，26 项牌面技能，其中赵忠〖祸众〗复用兵情篇发包既有实现）：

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
| WU015B | [张纮](sp/wu015b.md) | 分璧 | [说善](sp/wu015b.md#wu015b-1)、[柔服](sp/wu015b.md#wu015b-2) |
| WEI021A | [崔琰](sp/wei021a.md) | 分璧 | [雅俊](sp/wei021a.md#wei021a-1)、[代行](sp/wei021a.md#wei021a-2) |
| HAN028 | [许劭](sp/han028.md) | 别册 | [月评](sp/han028.md#han028-1)、[声威](sp/han028.md#han028-2) |
| SHU050 | [孙乾](sp/shu050.md) | 樽酒 | [说盟](sp/shu050.md#shu050-1)、[谦雅](sp/shu050.md#shu050-2) |
| WEI075 | [蒋干](sp/wei075.md) | 总集 | [盗书](sp/wei075.md#wei075-1)、[戴罪](sp/wei075.md#wei075-2) |
| JIN025 | [石崇](sp/jin025.md) | 樽酒 | [亿亿](sp/jin025.md#jin025-1) |
| HAN035 | [孔融](sp/han035.md) | 总集 | [名士](sp/han035.md#han035-1)、[礼让](sp/han035.md#han035-2) |
| JIN019 | [荀顗](sp/jin019.md) | 总集 | [明礼](sp/jin019.md#jin019-1)、[虚仪](sp/jin019.md#jin019-2) |

## 分包公共接线

- **包登记与白名单**：根目录 [`init.lua`](../../../../init.lua) 加载 `packages.qiao.pkg.qiao_sp`，[`pkg/qiao_mode/mode.lua`](../../../../pkg/qiao_mode/mode.lua) 将 `qiao_sp` 纳入模式白名单，并在对局开局安装首次明置追踪器和模式级规则技能 `qiao__sp_rules`。
- **公共辅助**：[`pkg/qiao_sp/common.lua`](../../../../pkg/qiao_sp/common.lua) 提供按房间隔离的武将牌首次明置窗口 `firstReveal`（在 `fk.GeneralShown` 溢出转野后锁定资格、在 `fk.GeneralRevealed` 以优先级 1 先于天然阴阳鱼消费一次）、装备区实体牌副类别计数 `equipSubtypeCount`（双副类别坐骑同时计入进攻与防御坐骑）、`<孤军>` 复用查询 `isGujun`（转调 `adaptation.lua`）与在场查询 `present`（转调 `removed_targets.lua`）。
- **模式级监听与状态栏**：[`pkg/qiao_sp/skills/sp_rules.lua`](../../../../pkg/qiao_sp/skills/sp_rules.lua) 统一维护每回合失牌计次、崔琰〖代行〗动态独立来源〖奸雄〗、许劭〖月评〗下轮额定回合重排、孙乾〖谦雅〗无效与下回合清除及荀顗〖虚仪〗本轮首次同势力受伤记录；[`pkg/qiao_mode/skill_status.lua`](../../../../pkg/qiao_mode/skill_status.lua) 接入「雅俊 +X／-1」与「谦雅」状态标签。
- **素材与界面**：第 01–02 批共 16 张普通立绘与 7 张客将立绘已由 `qiao__` 迁名为 `qiao_heg__`。[`pkg/qiao_sp/init.lua`](../../../../pkg/qiao_sp/init.lua) 支持 `guestCompanions` 客将珠联登记（孔融↔太史慈），[`skill_source_labels.lua`](../../../../pkg/qiao_mode/rules/skill_source_labels.lua) 对〖独进〗的 `<孤军>` 做富文本转义。

## 验证与未完成项

- 原生定向套件 [`tests/sp_batch01.lua`](../../../../tests/sp_batch01.lua)（10/10）与 [`tests/sp_batch02.lua`](../../../../tests/sp_batch02.lua)（9/9）合计 `sp` 组 19/19 通过，同步跑通 `smoke`、`client`、`mode` 及相关联动回归（`fa_lords_wqj`、`zongheng_generals`、`nu_generals`）。
- 专门的机器人策略扩展暂未新增（基本选牌、选人、响应与取消走原生请求）；李丰〖屯储〗牌面禁用提示沿用项目统一 `ProhibitSkill` 格式「屯储禁使用」（与图纸文字「屯储不能使用」的差异待复检确认）。真人客户端图鉴、立绘与联机重连验收见[开发状态](../../status.md#当前验收基线)。
