# 隐世·妙仙的隐士

[图纸与规则](../../../rules/yinshi-miaoxian-generals.md) · [实现导航](../README.md) · [分包注册](../../../../pkg/ziqiao_yinshi/init.lua) · [武将表和牌文](../../../../pkg/ziqiao_yinshi/data.lua)

“隐世”收录六名无固有势力的隐士。分包 `ziqiao_yinshi` 可以单独加载。管宁可作副将，其他五张隐士牌的技能只在选将时使用。每张隐士占一个候选位置。

| 编号 | 武将 | 技能 |
| --- | --- | --- |
| YS001 | [南华老仙](yinshi/ys001.md) | [〖肇始〗](yinshi/ys001.md#ys001-1) |
| YS002 | [胡昭](yinshi/ys002.md) | [〖护民〗](yinshi/ys002.md#ys002-1) |
| YS003 | [李意其](yinshi/ys003.md) | [〖纡料〗](yinshi/ys003.md#ys003-1) |
| YS004 | [高岱](yinshi/ys004.md) | [〖谦示〗](yinshi/ys004.md#ys004-1) |
| YS005 | [管宁](yinshi/ys005.md) | [〖扶教〗](yinshi/ys005.md#ys005-1) |
| YS006 | [嵇康](yinshi/ys006.md) | [〖任我〗](yinshi/ys006.md#ys006-1) · “嵇康”标记 |

## 同一次选将请求

[模式入口](../../../../pkg/ziqiao_mode/mode.lua)先将隐士与普通候选分开，沿用原有禁选、锁定势力和版本规则。[候选分配](../../../../pkg/ziqiao_yinshi/offers.lua)决定隐士位置并备齐其余武将。斗地主、二对二和人机对抗都不发隐士。选将时移去或未选用的隐士不进入普通武将牌堆或武将弃牌堆。上场后的管宁被变更时进入武将弃牌堆，不能再从普通武将牌堆或技能候选中取得。

当有人抽到隐士时，全桌使用同一个 [`Request`](../../../../pkg/ziqiao_yinshi/draft.lua)。[选将框](../../../../pkg/ziqiao_mode/qml/GuestRedrawBox.qml)和[隐士操作区](../../../../pkg/ziqiao_mode/qml/YinshiChoices.qml)按玩家自己的候选、座次、手牌与重摸进度更新。涉及本人的操作直接送到该席位。结算时由服务端复核当前候选和已消耗的位置。移去隐士不自动补牌。开启[同名替换](../../../rules/faction-ban.md#3-ban-002武将筛选和选将)时，只有本人在不同牌位上可选的版本都无法组成双将，才可展示并重铸。超时优先采用原候选能组成的双将，必要时换用同名版本，不自动发动可选隐士技能。

[起手处理](../../../../pkg/ziqiao_yinshi/opening.lua)复用[开局发牌](../../../../pkg/ziqiao_mode/rules/initial_hand.lua)。[个人势力范围](../../../../pkg/ziqiao_yinshi/catalog.lua)和[客籍判定](../../../../pkg/ziqiao_mode/rules/guest_factions.lua)随本局和操作者计算。嵇康的两张牌面分别显示对应技能原文。

## 验证范围

执行 `python scripts/test.py --group yinshi`。逐将页列出原生用例和使用预设回包的场景。另用[选将界面检查](../../../../scripts/check_general_selection_ui.py)和[图鉴检查](../../../../scripts/check_free_assign_ui.py)核对真实 Qt 控件。离屏环境中的房间通信、Lua 返回值与图鉴外壳由夹具提供。

真人多人联机、触屏操作、临近超时的同时提交和网络中断恢复仍待人工复测。未为隐士添加专用机器人策略。
