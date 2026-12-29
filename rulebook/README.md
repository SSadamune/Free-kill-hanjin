# 《汉晋规则集》工作底稿

本目录以外部《三国杀规则集》的条文为基础，作为汉晋改编的工作底稿。复制时沿用原条文，后续逐项修订。原始参考另见[外部来源副本](../assets/docs/rules/README.md)。

汉晋改编已修订叠置、平置、复原用词，并补充任意数量与弃置消耗的区别。外部 FAQ 与武将数据的来源见[资料登记](../assets/README.md)。具体采用与差异记录在[项目设计与裁定规范](../docs/rules/README.md)。

## 阅读入口

- [写法规范草案](../docs/rulebook/writing-guide.md)及[《三国杀官方规则集 V2.2》转写与页图](../assets/docs/sgs-v2.2/README.md)。这份扫描本单独登记，现有底稿的来源副本仍见上文。
- [条文与术语索引](index.md)
- [汉晋游戏牌目录及通则](content/cards/README.md)
- [定义与结算原则](definitions/settlement-principles.md)
- [描述术语示例：某人的牌](terms/description-terms/limit_card.md)
- [技能使用事件](events/use-skill.md)
- [使用牌事件](events/use-card.md)
- [阶段事件](events/phase.md)
- [牌的可使用条件](topics/card-usable-conditions.md)

## 改编与维护

正式《汉晋规则集》将在此底稿基础上，按汉晋国战规则修订补充，保持接近外部规则集的组织、格式与精炼文风。现有 `docs/rules/` 是[项目设计与裁定规范](../docs/rules/README.md)，提供汉晋改编依据，不是本规则集的另一版本，不能直接搬入作为正式条文。

当前具体规则引用统一指向本目录中的相同文件。尚未改编的基础条文与原参考资料一致，已确认的汉晋差异继续以对应项目规范明确标注；不能把尚未适配的底稿内容当作对汉晋差异的否定。逐项编纂时注明继承、修订或新增依据，并区分草案与已确认内容。代码存在、测试通过不自动构成规则确认。

程序接口、测试结果、开发进度及故障历史另存于[开发资料](../docs/development/README.md)，不混入正式规则正文。

### 编纂与审阅入口

[规则集编纂指南](../docs/rulebook/README.md)集中说明文档分工。[编纂与审阅流程](../docs/rulebook/review.md)说明怎样查证原书、试读条文和复核同类写法。

| 要核对的内容 | 查阅与维护位置 |
| --- | --- |
| 正文措辞、符号及原书先例 | [写法规范](../docs/rulebook/writing-guide.md#内容条文的取舍)收录可复用的写法。单条技能的取舍和出处写在对应篇章的“编校依据”中。 |
| 汉晋如何结算 | 从[项目裁定](../docs/rules/README.md)查公共机制和逐将裁定，按[条文索引](index.md)核对受影响的定义、事件和正文。 |
| 卡面与规范描述的分工 | 见[卡面描述与规范描述](../docs/rulebook/normalized-descriptions.md)。修订规则集措辞时保留玩家可见的卡面原文。 |
| 规则与程序是否一致 | 按[对照规则集与程序](../docs/development/README.md#对照规则集与程序)核查。[实装审阅索引](../docs/development/implementation/rulebook-audit-coverage.md)可按武将或牌名定位代码。结算或验证范围变化时更新[实现记录](../docs/development/implementation/README.md)。 |
| 编纂进度 | 见[规则资料编纂](../docs/rulebook/status.md)。 |

原资料的 `project-api/` 目标文件未随资料入库。相关引用保留在[外部来源副本](../assets/docs/rules/README.md)。查阅新月杀接口时，以锁定版本源码及[实现导航](../docs/development/implementation/README.md)为入口。原资料的上游版本及完整来源信息尚待核实。

[受伤](terms/description-terms/injured.md)和[AI 速度](terms/value-terms/aiSpeed.md)已标明正文缺失。外部来源副本中的对应文件损坏，待取得可核对的原条文后补录。

项目整体目标见[愿景说明](../docs/vision.md)，实装完成度见[开发状态](../docs/development/status.md)。
