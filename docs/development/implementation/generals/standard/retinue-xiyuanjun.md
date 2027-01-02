# 西园军

[翼从索引](../retinues.md)

<a id="xiyuanjun"></a>

## 西园军

- **标识与依据**：翼从 ID `ziqiao_heg__retinue_xiyuanjun`，技能 ID `ziqiao__retinue_skill_xiyuanjun`；源码 [retinue_skill_xiyuanjun.lua](../../../../../pkg/ziqiao_generals/skills/retinue_skill_xiyuanjun.lua)。规则见[标准武将表](../../../../rules/standard-generals.md)翼从西园军、[阶段事件](../../../../../rulebook/events/phase.md)、[展示](../../../../../rulebook/terms/card-op-terms/showCards.md)。

牌面原文见[石激桑武将列表.json](../../../../../assets/docs/石激桑武将列表.json#L836)的统领条目。

> 与你势力相同的角色出牌阶段开始时，你可以选择一名角色的一张手牌，本回合此牌对所有角色可见且其不能使用或打出之，其受到伤害后来源获得之。

- **实现与接口**：
  - `fk.EventPhaseStart` 以普通 `global + can_trigger + on_cost + on_use` 处理：触发条件是与西园军同势力的角色出牌阶段开始；当前阶段角色可以没有手牌。
  - 被选牌角色是“一名角色”，候选为全场有手牌的合法角色，不限制与西园军同势力（可选敌方，也可选当前空手的阶段角色以外的角色）。先选角色，再用 `askToChooseCard(flag="h")` 由引擎隐藏选牌；返回值用 `Card:getIdList` 规范化为单个 id，兼容 Card/ID/数组。
  - 每个西园军 owner 各自独立处理同一事件，不使用单一 `__done` 互相阻止。
  - 按[西园军原文](../../../../../rulebook/content/retinues.md#西园军)分开记录公开与禁用。`ziqiao_retinue_xiyuanjun_visible-turn` 通过[公共可见性接口](../../skill-ui.md#卜算交牌和获得牌的可见性)让所有角色看见该牌。普通转手后该牌仍公开至回合结束，同批交出的其他手牌各自判断可见性。
  - `@@ziqiao_retinue_xiyuanjun_lock-turn-inhand` 同时驱动牌面上的“西园军”和禁止使用、打出的判断，虚拟牌也检查实体子牌。离开手牌或回合结束时标签与禁用一起清除。发动时战报列出牌主和选中的牌，禁止查看手牌的旁观者只看到未知牌。持续公开不触发展示事件。
  - `fk.Damaged` 监听带标记牌的角色：有伤害来源时由来源经 `obtainCard` 获得该牌并清标记；无来源不获得。弃置、给予等其他操作不受用牌／打出限制影响。
- **验证依据**：[han_retinues.lua](../../../../../tests/han_retinues.lua) 覆盖当前阶段角色空手、所选敌方角色有手牌也可选；选中手牌对其他角色可见、持有者不能使用（含该子牌的虚拟牌也不能使用）；受伤后伤害来源获得该牌、标记清理。历史记录见[共享验证证据](../verification-evidence.md#han_retinues)。
- **边界**　无伤害来源时跳过取牌。多张同时带标记时现有伤害结算只取一张。翼从取得和失去技能由统领公共流程覆盖。

### 手牌标记排查

旧用例验证了旁人能看见牌、牌主不能使用牌，漏掉了牌主如何辨认这张牌。0.5.28 客户端只把以 `@` 开头的牌标记交给界面。原先两个内部标记均不显示，牌主手中有两张相同的【闪】时无法分辨。现在用例还核对牌主客户端的两张牌、打出限制、战报、重连快照和回合末清理。

〖问计〗、〖量反〗、〖忿傲〗、〖突袭〗、〖敏思〗和〖秘备〗已有牌面标记，但[公共选牌框](../../../../../pkg/ziqiao_mode/qml/ZiqiaoCardSelectionBox.qml)默认隐藏了标记。现在按现有权限显示明牌上的标签。[离屏检查](../../../../../scripts/check_card_selection_ui.py)给明暗两张牌传入相同的双标记，验证明牌同时显示、暗牌完全隐藏。〖昭然〗、〖武督〗公开整手牌，沿用原有公开状态和战报。
