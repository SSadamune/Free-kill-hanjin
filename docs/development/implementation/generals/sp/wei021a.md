# WEI021A 崔琰

[SP 索引](../sp.md) · [分包登记](../../../../../pkg/ziqiao_sp/data.lua) · [石激桑武将列表](../../../../../assets/docs/石激桑武将列表.json#L5159) · 规则依据：PR #106 图纸（`755dfb60`）

<a id="wei021a-1"></a>

## 雅俊

> 摸牌阶段，你可以多摸一张牌，然后与一名角色拼点：若你赢，你本回合手牌上限+X（X为场上暗置武将牌数，至少为1）；若你没赢，你本回合手牌上限-1。

`ziqiao__skill_wei021a_1` 在 `fk.DrawNCards` 可选令 `data.n = data.n + 1`，并在 `fk.AfterDrawNCards` 与一名可拼点角色拼点。拼赢时统计在场角色暗置武将牌张数（最少为 1），没赢（含平局）记 `-1`，通过 `room:setPlayerMark` 写入 `ziqiao_sp_yajun-turn` 并由 `maxcards` 修正上限；客户端 [`skill_status.lua`](../../../../../pkg/ziqiao_mode/skill_status.lua) 在手牌上限明细中显示「雅俊 +X」或「雅俊 −1」，回合末清除。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_wei021a_1.lua)

<a id="wei021a-2"></a>

## 代行

> 锁定技，若你君主在场，则其拥有“奸雄”，否则你拥有“奸雄”。

`ziqiao__skill_wei021a_2` 由 [`SP.syncDaixing`](../../../../../pkg/ziqiao_sp/common.lua) 与 [`ziqiao__sp_rules`](../../../../../pkg/ziqiao_sp/skills/sp_rules.lua) 联合监听明暗置、失技、阵亡与伤害事件，通过独立来源 `#ziqiao_sp_daixing_source` 授予或撤回曹操〖奸雄〗（`ziqiao__skill_wei001_1`）。仅崔琰明置且技能有效时生效，暗置崔琰不能借此亮将；己方君主（含群客将对应的群君主）在场时授予君主，否则授予崔琰本人；撤回时调用 `CardSkills.detachSource`，不伤及接收者原有独立〖奸雄〗来源。[技能源码](../../../../../pkg/ziqiao_sp/skills/skill_wei021a_2.lua)

## 验证

- 覆盖 4 暗将拼赢「雅俊 +4」、全明拼赢「雅俊 +1」、平局「雅俊 −1」与回合末清除；覆盖代行无君主自持、魏君主与群客将君董卓入场转移、暗置撤回。君主原有〖奸雄〗时，同一次受伤可发动两份，暗置崔琰后只剩原有的一份。[原生用例](../../../../../tests/sp_batch02.lua#L204-L347)
