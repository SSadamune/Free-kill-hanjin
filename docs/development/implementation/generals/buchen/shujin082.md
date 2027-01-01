# SHU&JIN082 罗宪

不臣篇普通武将。武将 ID 为 `ziqiao_heg__shujin082`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/shu-jin082-luoxian.md)

<a id="shujin082-1"></a>

## 〖孑守〗

> 当你成为其他势力角色使用牌的唯一目标后，你可以弃置其一张牌，然后除其外的角色依次选择是否明置一张武将牌并与你各摸一张牌，直到有角色如此做，无则你选择一项：1.本回合此技能失效；2.失去1点体力，摸两张牌。

其他势力角色使用牌且罗宪成为唯一目标后，罗宪可以发动〖孑守〗。暗将来源本身按“其他势力角色”处理，无论罗宪是否明置都可发动。 接线入口为 `fk.TargetConfirmed`。 [ziqiao__skill_shujin082_1](../../../../../pkg/ziqiao_buchen/skills/skill_shujin082_1.lua)

[机器人策略](../../robot-ai.md#逐技能策略总表) · [原生请求用例](../../../../../tests/robot_skill_decisions.lua#L550)。优先弃置敌方的牌，响应者考虑明置后的共同摸牌收益。无人响应时比较失去体力摸两张与停止，避免致命代价。

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/shu-jin082-luoxian.md#验收场景)
