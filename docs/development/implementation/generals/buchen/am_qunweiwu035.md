# AM(QUN&WEI&WU035) 公孙渊

不臣篇专属野心家。武将 ID 为 `ziqiao_heg__am_qunweiwu035`。[分包索引](../buchen.md) · [逐将裁定与卡图](../../../../rules/generals/am-qun-wei-wu035-gongsunyuan.md)

<a id="am-qunweiwu035-1"></a>

## 〖怀贰〗

> 出牌阶段限一次，你可以展示手牌并弃置其中一种颜色的牌，令至多等量名角色各交给你至少一张牌，然后你移除其中交牌最少的一名角色的副将，将之置于武将牌上，称为“异”。

〖怀贰〗展示手牌后弃置其中一种颜色的牌（不能选择没有对应牌的颜色来弃置零张牌，因此如果展示的手牌只有一种颜色，就必须全部弃置），再根据实际弃牌数限定被要求交牌的角色人数；这些角色各交出至少一张牌后，公孙渊从交牌最少者中选择一人，移除其副将并置于武将牌上作为“异”。 接线入口为 `active`。 [ziqiao__skill_am_qunweiwu035_1](../../../../../pkg/ziqiao_buchen/skills/skill_am_qunweiwu035_1.lua)

「异」与[「戮」](am_wu122.md#am-wu122-1)共用公开武将牌列表。头像显示张数，悬停列出全部武将名，点击可查看武将牌。[原生专项](../../../../../tests/buchen_versions.lua)核对第三张「异」加入后本人和其他角色的弹窗名单。

<a id="am-qunweiwu035-2"></a>

## 〖恣睢〗

> 锁定技，结束阶段，若X小于等于体力上限，则你摸X张牌（X为“异”数），否则你死亡。

〖恣睢〗在结束阶段将“异”的数量与公孙渊的体力上限进行比较，如果未超出则摸等量张牌，如果超出则直接死亡。 接线入口为 `fk.EventPhaseStart`。 [ziqiao__skill_am_qunweiwu035_2](../../../../../pkg/ziqiao_buchen/skills/skill_am_qunweiwu035_2.lua)

## 验证

[登记及卡面检查](../../../../../tests/buchen_generals.lua) · [图纸验收场景](../../../../rules/generals/am-qun-wei-wu035-gongsunyuan.md#验收场景)

- [ZisuiDrawsAtLimitAndKillsOverLimit](../../../../../tests/buchen_versions.lua#L162)
