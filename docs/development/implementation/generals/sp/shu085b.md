# SHU085B 傅佥

[SP 索引](../sp.md) · [分包登记](../../../../../pkg/ziqiao_sp/data.lua) · [石激桑武将列表](../../../../../assets/docs/石激桑武将列表.json) · 规则依据：PR #106 图纸（`755dfb60`）

<a id="shu085b-1"></a>

## 绝途

> 锁定技，结束阶段，你摸牌至体力上限（至多摸至五张），然后进入鏖战状态；已进入则改为移除副将；已移除则改为视为使用一张【决斗】。

`ziqiao__skill_shu085b_1` 为锁定技，结束阶段先摸牌至 `min(5, player.maxHp)`，再按三档互斥分支仅执行当前一档（同次结算不连跳）：若未处于鏖战（`BattleRoyal.inBattleRoyal`）则通过 [`battle_royal.lua`](../../../../../pkg/ziqiao_mode/rules/battle_royal.lua) 的 `BattleRoyal.syncPersonal(room, player, SP.JUETU_BR_KEY, true)` 进入持久个人鏖战；若已鏖战且仍有非士兵非君主副将则执行 `H.removeGeneral(player, true)`；否则在有合法目标时强制选择一名其他角色视为使用一张【决斗】。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_shu085b_1.lua)

## 验证

- 覆盖蜀主、姜维（`SHU012`）珠联与「樽酒」角标；覆盖傅佥任主将连续三个结束阶段依次触发“摸至 4 张 + 进入个人鏖战”、“摸至 4 张 + 移除副将”、“摸至 4 张 + 视为对敌方使用【决斗】”，不出现单次连跳。[原生用例](../../../../../tests/sp_batch08.lua)
