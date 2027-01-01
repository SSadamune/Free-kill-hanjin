# WEI&WU080 文钦

不臣篇普通武将。武将 ID 为 `ziqiao_heg__weiwu080`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-wu080-wenqin.md)

<a id="weiwu080-1"></a>

## 〖犷骜〗

> 你使用【杀】可以多指定一个目标；攻击范围内有你的其他角色使用【杀】可以多指定你为目标。当你指定或成为此【杀】的目标后，若你的手牌数为偶数，你摸一张牌，然后你可以令此【杀】对任意名目标无效。

〖犷骜〗后半段的触发前提，是这张【杀】确实通过前半段效果追加过目标：文钦使用【杀】时可以额外指定一名目标；其他角色使用【杀】时，其攻击范围内须含有文钦，且确实将文钦追加为额外目标。其他角色使用【杀】时，只有文钦已明置、〖犷骜〗已公开（`hasShownSkill`）才向用牌者提供追加文钦的选项；暗置文钦不能因其他角色的【杀】触发此技能。 接线入口为 `fk.AfterCardTargetDeclared`、`fk.TargetSpecified`、`fk.TargetConfirmed`。 [ziqiao__skill_weiwu080_1](../../../../../pkg/ziqiao_buchen/skills/skill_weiwu080_1.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-wu080-wenqin.md#验收场景)

- [GuangaoSkipsUnmodifiedSlashAndOffersAllFinalTargets](../../../../../tests/buchen_lower.lua#L131)
- [GuangaoRequiresShownSkillWhenAnotherPlayerUsesSlash](../../../../../tests/buchen_lower.lua)：暗置文钦不向其他用牌者提供追加目标，明置后恢复。
