# 隐世·妙仙的普通武将

[图纸与规则](../../../rules/yinshi-miaoxian-generals.md) · [实现导航](../README.md) · [分包注册](../../../../pkg/ziqiao_miaoxian/init.lua) · [武将表和牌文](../../../../pkg/ziqiao_miaoxian/data.lua)

“妙仙”在六个势力各有两张普通武将牌，共 22 项技能。每张贡献 1.5 点体力，主副将沿用原有配将流程。分包 `ziqiao_miaoxian` 可以单独加载，不依赖隐士选将。普通与客将共用编号。

| 编号 | 武将 | 技能 |
| --- | --- | --- |
| HAN059 | [董扶](miaoxian/han059.md) | [〖望气〗](miaoxian/han059.md#han059-1) · [〖分野〗](miaoxian/han059.md#han059-2) |
| HAN061 | [张陵](miaoxian/han061.md) | [〖正一〗](miaoxian/han061.md#han061-1) · [〖道法〗](miaoxian/han061.md#han061-2) |
| WEI059 | [管辂](miaoxian/wei059.md) | [〖推演〗](miaoxian/wei059.md#wei059-1) · [〖命诫〗](miaoxian/wei059.md#wei059-2) |
| WEI100 | [周宣](miaoxian/wei100.md) | [〖寤寐〗](miaoxian/wei100.md#wei100-1) |
| SHU056 | [周群](miaoxian/shu056.md) | [〖运转〗](miaoxian/shu056.md#shu056-1) · [〖求签〗](miaoxian/shu056.md#shu056-2) · “签” |
| SHU061 | [诸葛果](miaoxian/shu061.md) | [〖祈禳〗](miaoxian/shu061.md#shu061-1) · [〖羽化〗](miaoxian/shu061.md#shu061-2) |
| WU081 | [孙寒华](miaoxian/wu081.md) | [〖冲虚〗](miaoxian/wu081.md#wu081-1) · [〖汇灵〗](miaoxian/wu081.md#wu081-2) |
| WU100 | [吴范](miaoxian/wu100.md) | [〖应验〗](miaoxian/wu100.md#wu100-1) |
| QUN073 | [张琪瑛](miaoxian/qun073.md) | [〖真仪〗](miaoxian/qun073.md#qun073-1) · [〖点化〗](miaoxian/qun073.md#qun073-2) · 附加入口 `ziqiao_dianhua&` |
| QUN240 | [葛玄](miaoxian/qun240.md) | [〖饮丹〗](miaoxian/qun240.md#qun240-1) · [〖敕鬼〗](miaoxian/qun240.md#qun240-2) |
| JIN061 | [魏华存](miaoxian/jin061.md) | [〖上清〗](miaoxian/jin061.md#jin061-1) · [〖存思〗](miaoxian/jin061.md#jin061-2) |
| JIN101 | [张盛](miaoxian/jin101.md) | [〖渡劫〗](miaoxian/jin101.md#jin101-1) · [〖寻道〗](miaoxian/jin101.md#jin101-2) |

## 共用机制

- [卜算](../../../../pkg/ziqiao_mode/rules/scry.lua)在各个卜算入口统一处理〖命诫〗，再由[换牌流程](../../../../pkg/ziqiao_miaoxian/exchange.lua)处理〖推演〗、〖祈禳〗的交换。判定牌和卜算牌都按实体位置核对。
- [移出游戏](../../../../pkg/ziqiao_mode/rules/removed_targets.lua)供〖寤寐〗与【调虎离山】共用。[装备借用](../../../../pkg/ziqiao_miaoxian/dianhua.lua)复用装备原有费用和结算，按时机检查其发动条件。
- [资料导入](../../../../scripts/import_general_metadata.py)登记头像、两版署名和文字台词。图鉴搜索按传入范围和顺序匹配，兼容仅接受一个过滤条件参数的核心。

## 验证范围

执行 `python scripts/test.py --group miaoxian`。[分包测试](../../../../tests/miaoxian_roster.lua)核对六个模式、武将、客籍、称号、技能及珠联。逐将页列明技能回归，部分请求通过固定回包控制分支。普通牌和相关装备的客户端选择另见[选牌与猜牌检查](../../../../scripts/check_card_selection_ui.py)。

自动化不能替代真人多人联机。重点复核私看手牌、〖应验〗扣置到公开的顺序、〖点化〗取消和多个装备响应同一时机。12 名武将的发动和应对见[妙仙分包的策略覆盖](../robot-ai.md#妙仙分包的策略覆盖)。
