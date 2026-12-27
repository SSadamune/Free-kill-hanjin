# HAN005 何进

## 谋诛

卡面原文见[标准武将表](../standard-generals.md)。[〖谋诛〗](../../../rulebook/content/generals/standard/han.md#han005)以令一名其他角色将一张手牌交给何进为[发动消耗](../../../rulebook/definitions/skill-elements.md#有消耗)。只有能交出一张手牌的其他角色可选。没有合法人选时不能发动。

需明置何进时，依[明置流程](../../../rulebook/events/change-state.md#因发动暗置武将牌的技能而明置)，由该角色在明置前选定手牌，明置后执行[交给](../../../rulebook/terms/card-op-terms/give.md)。依[“然后”的裁定](../general-principles.md#易读描述的时机与然后)，执行交牌后才比较双方当前手牌数。即使该角色交出了最后一张手牌，也要比较。

若该角色的手牌数小于何进，其按正常目标条件视为使用普【杀】或【决斗】。在[牌被使用时](../../../rulebook/events/use-card.md#牌被使用时)，若当时至少一个目标与何进同势力，使用者弃置一张牌。这次弃置在指定目标时点及牌的效果结算前完成。

具体时点依据 [#25 的补充说明](https://github.com/SSadamune/Free-kill-hanjin/issues/25#issuecomment-7030674295)。

## 构难

[〖构难〗](../../../rulebook/content/generals/standard/han.md#han005)在[死亡后](../../../rulebook/events/death.md#死亡后)生效。若有[杀死](../../../rulebook/terms/description-terms/killer.md)何进的角色，本局内以普【杀】为渠道的伤害按下列两个时机分别处理。

1. [造成伤害时❶](../../../rulebook/events/damage.md#造成伤害时1)，若该角色是伤害来源，伤害值+1。
2. [受到伤害时❷](../../../rulebook/events/damage.md#受到伤害时2)，若该角色受到此伤害，伤害值+1。

开发者确认两项独立执行。同一次伤害若两个时机均满足条件且均能执行，合计加2点。只看渠道的牌名，不以伤害属性判断。
