# EM(SHU013) 君刘禅

[发包索引](../fa.md) · [卡面、大旗、专装与逐将裁定](../../../../rules/generals/em-shu013-liushan.md) · [原生专项](../../../../../tests/fa_lords_hws.lua)

<a id="em-shu013-1"></a>

## 延熙与续统辅臣诏

在场蜀势力角色有珠联则手牌上限加一，无珠联则攻击范围加一。刘禅的准备阶段若体力值为全场最低（含并列），可以失去〖延熙〗，使曾获得珠联的蜀角色各再获得一枚。记录同时覆盖双亮、升变和技能带来的珠联。[延熙](../../../../../pkg/ziqiao_bingqing/skills/skill_em_shu013_1.lua) · [领取与留蜀](../../../../../pkg/ziqiao_bingqing/fa_shu.lua)

机器人与实际补发共用按领取历史确定的在场蜀势力名单，预计至少两人可各获得一枚时才接受准备阶段的询问。原生回归覆盖仍持有、已用掉，以及只有一名符合条件的蜀角色三种局面。[机器人原生回归](../../../../../tests/robot_hegemony_resources.lua)

正常继位失败且君刘禅仍有旗时，在其死亡奖惩之后逐人询问。接受者失去 1 点体力，阻止此次转野且存活时获得〖战绝〗。执行〖战绝〗时将所有手牌作为【决斗】的材料，结算后按此牌实际造成的伤害摸牌并记录使用者本阶段由此法摸牌的张数。[战绝](../../../../../pkg/ziqiao_bingqing/skills/zhanjue.lua) · [技能卡原图](https://i0.hdslb.com/bfs/new_dyn/9e226b75e1cb7ef918bc7e02a876f53013446044.jpg)

<a id="em-shu013-2"></a>

## 平明

每轮一次，目标当前须有珠联标记，可以选自己或其他势力角色。目标摸一张并获得普通刘禅的〖放权〗，到君刘禅下一个回合开始到期（包括额外回合）。[平明](../../../../../pkg/ziqiao_bingqing/skills/skill_em_shu013_2.lua) · [放权](../../../../../pkg/ziqiao_generals/skills/skill_shu013_2.lua)

<a id="em-shu013-3"></a>

## 义兴

结束阶段选择将场上【锦绣征袍】移入自己的空防具栏，或选择自己的防具置入一人的装备区。后者可替换旧防具，置入成功后只对没有珠联者补充一枚。[义兴](../../../../../pkg/ziqiao_bingqing/skills/skill_em_shu013_3.lua) · [锦绣征袍](../../../../../pkg/ziqiao_cards/skills/jinxiu_zhengpao.lua)
