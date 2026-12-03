# WEI&HAN088 阎柔

不臣篇普通武将。武将 ID 为 `qiao_heg__weihan088`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/wei-han088-yanrou.md)

<a id="weihan088-1"></a>

## 〖归信〗

> 其他角色的出牌阶段限一次，其可以将【杀】当【远交近攻】使用（须指定你距离1以内的角色），你可以取消之并令其获得此【杀】。

〖归信〗由其他角色在自己的出牌阶段将【杀】当【远交近攻】使用，且必须指定阎柔距离 1 以内的角色为目标。 接线入口为 `fk.TargetSpecifying`。 [qiao__skill_weihan088_1](../../../../../pkg/qiao_buchen/skills/skill_weihan088_1.lua)

<a id="weihan088-2"></a>

## 〖地载〗

> 阵法技，每回合限一次，与你处于同一队列的角色受到伤害时，此队列的其余角色可以将此伤害转移给自己。

〖地载〗检查明置且有效的技能来源，暗置技能不能预亮。满足队列条件时按行动顺序询问其余队列成员，实际转移才计次。回归覆盖主将暗置、副将明置时无人收到询问，以及明置阎柔后由队友承担伤害。[队列询问回归](../../../../../tests/buchen_middle.lua) · 接线入口为 `fk.DamageInflicted`。 [qiao__skill_weihan088_2](../../../../../pkg/qiao_buchen/skills/skill_weihan088_2.lua)

## 验证

联测反馈 153 的回归从其他角色的出牌按钮进入〖归信〗，选中【杀】后，在客户端按场上明置〖归信〗的角色筛选目标。用例把确认回包交回服务端，验证【远交近攻】生效后的双方摸牌和阶段次数。[客户端选牌与结算回归](../../../../../tests/client_active_skills.lua)

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/wei-han088-yanrou.md#验收场景)
