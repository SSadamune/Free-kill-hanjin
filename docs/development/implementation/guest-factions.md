# 客将：实现与验证

游戏语义见[对应规则](../../rules/guest-factions.md)；当前实装与待办见[开发状态](../status.md)。本页保留接口、接线和验收依据，不替代规则裁定，历史覆盖说明不代表已完成全部人工验收。

## 扩展内实现

禁选结果确定后，房间保存每张牌本局可用的原有主势力与客籍。部分主势力被禁时，发将和配将同时保留两类可用势力。重抽资格另按印刷主势力与本局允许集判定。技能按实际入场势力判定客将身份。[客将规则](../../rules/guest-factions.md#本局主势力) · [孟达验收场景](../../rules/generals/wei-shu079-mengda.md#验收场景) · [PR #92](https://github.com/SSadamune/Free-kill-hanjin/pull/92)

| 内容 | 文件/接口 |
| --- | --- |
| 房主候选/上限与允许集 | `pkg/qiao_mode/rules/faction_ban.lua`：`resolveSettings`、`plan`、`registerKingdom`；候选外不可选 |
| 客将势力登记与逐房间解析 | `pkg/qiao_mode/rules/guest_factions.lua`：`registerGuest(name, kingdoms)`、`resolve(name, allowed, replacementEnabled)`、`factionsOf(room, name)`、`pairKingdoms(room, main, deputy)`、`store(room, factions)` |
| 开局将池、版本替换与状态落盘 | `pkg/qiao_mode/rules/general_pool.lua`：`resolve(room, versionPlan, options)`、`apply(room, built)` |
| 选将请求、重抽、服务端复核 | `pkg/qiao_mode/rules/selection.lua` |
| 武将弃牌堆与引擎入口拦截 | `pkg/qiao_mode/rules/general_discard.lua` |
| 重抽客户端 | `pkg/qiao_mode/qml/GuestRedrawBox.qml`、`qiao_heg_pair` 客户端选将规则 |
| 正式/测试内容 | 正式登记见 `pkg/qiao_generals/data/standard.lua` 及阵势包的 `zhen_shi*.lua`。独立测试内容见 `tests/support/guest_allegiance_content.lua` |

### 技能查询武将牌的势力

服务端统计、去重或匹配武将牌势力时，调用 [`Guest.availableKingdoms(room, name)`](../../../pkg/qiao_mode/rules/guest_factions.lua)。它读取房间解析结果，再过滤自由选将可能保留的禁选本籍。直接读取 `Ban.affiliations` 会漏掉生效的客籍。〖嗜戮〗、〖凶虐〗、〖焚心〗、整理“荐”和诸王敕封册遵循[同一规则](../../rules/guest-factions.md#局中武将牌的势力)。

检查个人变更权限时用 `Guest.factionsOf(room, name, player, true)`，暗置武将牌能否响应指定势力用 `Deferred.cardSupports` 并检查角色可选势力。判断是否以客将身份上场另查 `Guest.enteredAsGuest`。[验收范围](generals/verification-evidence.md#局中武将牌势力)

### 房间状态与配将

三个模式共享 `qiao_guest_replacement` 复选框，缺省开启。开局版本计划、将池解析及后续查询共用该设置。客籍开关不决定重抽资格。锁定势力国战的重抽候选为空。〖济世〗的换将段同时检查房间设置和提供技能的武将牌本局以客将身份上场的记录。

- `qiao_general_factions_v1` 保存每张入池牌本局可用的 `kingdoms` 和其中的 `guestKingdoms`。来源分为 `original`、`mixed`、`guest` 和 `wild`。同时保留可用主势力和客籍的牌使用 `mixed`。
- `recordEntry` 在开局落将和公共变更成功后按实际使用的势力记录入场身份。开局使用选定的势力，同势力变更使用候选所属的实际势力。`mixed` 牌也可能以客籍入场。〖济世〗和开局〖应期〗查询随牌保留的入场记录。见[技能中的客将身份](../../rules/guest-factions.md#技能中的客将身份)。
- 完成[势力禁选](../../rules/faction-ban.md)和[野心家效忠](../../rules/wild-allegiance.md)的版本规划后，逐张解析保留名单。先保留可用的印刷主势力，再在至少一个印刷主势力不可用时并入可用客籍。解析结果没有任何可用势力时，武将牌移出本局并加入 `disabled_generals`。
- `pairKingdoms` 使用房间结果而非引擎全局定义：双方各取本局可用势力求交集；野心家原版只能作主将，按其副将的本局势力确定候选势力。发将、候选校验、势力候选记录和最终落将都调用同一接口。大合集与自由模式默认记录全部合法势力，首次明置或效果需要时再确定；见[延迟确定势力](deferred-kingdom.md)。
- 选将请求构造 `pairing` 时信任已经发放的候选牌，不再用 `Fk:canUseGeneral` 的当前房间状态二次过滤；即使该运行时状态短暂不可用，也不会丢掉整组候选或野心家主将的合法副将。`extraData.wild` 同时从原始候选补齐，确保客户端始终把野心家标记为只能作主将。
- 禁选前候选集 `C` 完全由房主预先选择，默认魏蜀吴群汉晋六势力；不从将池、主势力、客将势力或效忠版势力推断。客将势力与主势力、效忠版势力同受本局允许集约束，候选外不可选；仅作为客将势力出现的势力不再单独计数。

### 自愿重抽与弃牌堆

1. [`Guest.canRedraw`](../../../pkg/qiao_mode/rules/guest_factions.lua)统一判断[重抽资格](../../rules/guest-factions.md#自愿重抽与弃牌堆)。普通武将牌的印刷主势力非空且与本局允许集没有交集、本人未发动〖任我〗、模式允许重抽时才符合条件。客籍、置灰状态、候选来源均不参与判断。
2. `Selection.askData` 通过 `Guest.redrawCandidates` 过滤已失败的牌并生成 `extraData.guests`。客户端只用这份名单显示「重抽」及预留空间。普通选将与隐士选将都由 `Selection.redrawSlot` 核对牌位和原牌名，`Selection.applyRedraw` 再调用 `Guest.canRedraw`，从剩余将池及本席预留牌中优先补成合法组合。原本无组合的隐士框允许逐张补齐，自由选将保留跨势力配将权限。
3. 只有找到合法补发时才移除原候选、从本房间将池补发并记入弃牌堆；补发失败时原候选、候选顺序和将池都不变，并记录 `qiao_guest_redraw_failures_v1`。
4. 补发牌回到原牌位。新牌按相同条件判断，其余候选保留原有重抽权。若补发失败，保留原牌并关闭该牌的重抽按钮。多人重抽按服务端收到请求的顺序使用剩余将池。
5. 重抽成功换下的实体武将牌，以及变更武将成功换下的旧武将牌，都立即加入 `qiao_general_discard_v1` 与 `disabled_generals`，并从 `general_pile` 移除。`general_discard.lua` 在汉晋房间内拦截 `getNGenerals`、`findGeneral`、`findGenerals`、`askToChooseIniticalGeneral`和 `returnToGeneralPile`，本局后续取将及回池都不会重新放入；其他模式不受影响。
6. 最终选将使用原生 `ChooseGeneralModel` 与 `qiao_heg_pair` 规则，普通选将、升变提示及重抽按所需界面加载对应组件。服务端按本局势力结果重新验证主副将、同名替换和重复牌。超时、取消、越界或非法组合回退到该玩家仍合法的候选组合。势力默认在首次明置时确定；关闭延迟选项时仍在合法交集中单独询问并校验。实现见[延迟确定势力](deferred-kingdom.md)。

通用移除也使用这个武将弃牌堆。上游把成功移除的牌换成士兵后，会先归还旧将再触发「移除武将牌后」。汉晋在这一次归还时将旧将记入弃牌堆，后续技能在该时机内就已无法检索它。移除被阻止时，原将及将池保持原状。

### 开局选将布局

九名候选分两行时，旧版客将选将页给每行和主副将槽固定预留重抽空间，叠加房间偏上的弹窗位置，导致标题被裁切。`GuestRedrawBox.qml` 现在在开窗及更新时按各行的重抽资格留位，无按钮时两行间隔 8 个逻辑像素。有重抽资格的武将牌选入主副将槽后仍能重抽，补发后各行位置保持不变。该页和普通选将页共用 `SelectionBoxFit.qml`，在弹窗显示和房间高度变化时校正位置，高度不足时等比缩小。

普通页和客将页都将八名候选排成一行，九名排成 5＋4，十名排成 5＋5。客将页每个有重抽按钮的候选行各增加 28 个逻辑像素，主副将槽只要有候选可重抽就另留 28 个逻辑像素。同一行多个按钮共用这段高度。

[离屏布局回归](../../../scripts/check_general_selection_ui.py)覆盖两种选将页的行列、重抽按钮分布、窗口变矮、选入主副将槽、确认和重抽请求。十名候选由测试模型提供。安装包复核使用原生选将模型、武将牌和按钮，房间、游戏数据、图形特效及发往服务端的通知使用替身。

### 边界

- 正式标准包有 51 张武将登记客将势力，君临天下新增 9 张。阵、势包按[图鉴牌面](../../rules/zhen-shi-generals.md#客将势力)填写 `guests`，随正式武将一起注册。孙策按牌面顺序登记群、汉。`tests/support/guest_allegiance_content.lua` 的独立测试武将不进入正式将池。
- 服务端请求提供各候选的客将重抽资格，局内武将牌在统一入口读取房间状态展示势力。自动化覆盖重抽请求、选将规则、服务端复核和状态落盘。各显示场景的验收范围见[客将显示验证](#客将插画)。

### 客将个人头像

大厅「个人信息」将输入的头像 ID 原样发给 [UpdateAvatar](https://github.com/Qsgs-Fans/FreeKill/blob/v0.5.25/src/server/room/lobby.cpp)，[等候室](https://github.com/Qsgs-Fans/FreeKill/blob/v0.5.25/src/server/room/room.cpp)也按该 ID 同步。客户端 `SkinBank` 用 `getGeneralData` 判断扩展目录，仍用输入的完整 ID 拼接文件名。未注册的名称原会落到貂蝉所在扩展，无法读取汉晋图片。

[客户端查询](../../../pkg/qiao_mode/client.lua)为未注册的 `qiao_guest__<编号>` 头像和[武将资料](../../../pkg/qiao_mode/general_metadata.lua)中明确列出的 18 个 `qiao__` 插画 ID 指定 `qiao` 目录。旧编号同时补齐聊天名称，未列出的普通 ID 保留原生查询结果。无需进入房间，不读取客将替换状态，也不往将池或图鉴加入武将。无对应图片时由引擎显示默认占位图。文件命名见[客将个人头像](../assets.md#客将个人头像)，查询回归见 [client_query_paths.lua](../../../tests/client_query_paths.lua)。

原生 `Avatar.qml`、`WAvatar.qml` 和 `AvatarCardItem.qml` 优先读取 `image/generals/avatar/<头像 ID>.jpg`，缺少时固定裁取完整插画的 `(61, 20, 128, 128)`。客刘夫人参照用户提供的 `QUN102 刘夫人.png` 构图，用 System.Drawing 从 [250×292 客将原图](../../../image/generals/qiao_guest__qun234.jpg)左上角起向右 50、向下 59 像素，截取 128×128，按 JPEG 质量 98 保存为[个人头像](../../../image/generals/avatar/qiao_guest__qun234.jpg)。构建和运行均无需参考 PNG。其他偏框头像也使用这一原生目录，单人、多人和翼从的坐标及重建方式见[个人头像](../assets.md#客将个人头像)。

聊天框 `AvatarChatBox.qml` 直接用 `Lua.tr(general)` 翻译头像 ID。原先只接通了取图，括号里会显示原始 ID。[扩展入口](../../../init.lua)在各分包加载武将名后，通过[武将资料](../../../pkg/qiao_mode/general_metadata.lua)为有客将插画的头像登记「客＋武将名」，例如「客曹节」。未收录进图鉴的 7 张客将头像按[石激桑武将列表](../../../assets/docs/石激桑武将列表.json)单独登记译名。

### 客将插画

图鉴、局内完整牌和主桌面头像的显示规则见[客将插画显示表](../guest-illustrations.md#显示行为)。原本完整牌和部分弹窗分别从候选数据或角色势力取徽记，头像和缩略牌又走各自的换图路径。同一武将因此可能在不同组件显示不同的牌面。房间客籍映射现也避开了 Qt 6.10 未支持的 `Object.fromEntries`。

- 武将一览的「君临天下」分页先排君主、普通武将、翼从，各类内部按阵、势、变、权，再按汉、魏、蜀、吴、群、晋与牌面编号。翼从按已登记的统领来源排序，多个来源取该顺序中最早的一位。图鉴只重排展示结果，选将池独立读取武将登记。「客将」开关在「筛选」和「反选」之间，用于预览已登记的客将插画和客将势力。图鉴列表、详情牌和名字链接标题共用同一势力列表：开启且武将牌有客将势力时使用全部登记客将势力，其余情况使用全部印刷主势力。缺少客将图时独立回退到默认插画。
- [`GeneralCardPresentation.appearanceFor`](../../../pkg/qiao_mode/qml/GeneralCardPresentation.qml) 按武将程序 ID 返回客将图和最终牌面势力。房间的势力字、阴阳鱼及边框共用 `displayCardFactions()`。禁选同步后，没有可用势力的普通武将有一条空列表记录。初始化和重连时等待名单期间，牌面使用印刷主势力。客将插画由房间设置或图鉴预览开关控制。
- 选将、确认区、自由选将、重抽、换将、赐、知己知彼、尚义和祸水候选共用牌面。原生角色详情、缩略牌、战报、武将牌堆、技能弹窗、动画和 `general:` 武将牌面也由房间接入。完整牌经 `GuestCardAppearance.qml` 接线，势力边框与徽记布局分别使用共享组件。[势力徽记](../../../pkg/qiao_mode/qml/GuestFactionBadges.qml)跟踪原生完整牌的两个宽 34 的势力图。无势力时隐藏两图，单、双势力沿用原生图，三势力及以上改用分行徽记，同时调整体力和姓名位置。[GuestIllustration.picture](../../../pkg/qiao_mode/qml/GuestIllustration.js) 对汉晋武将保留完整编号，将 `qiao_heg__` 或旧 `qiao__` 前缀换成 `qiao_guest__`，用空目录参数调用 `SkinBank.getGeneralExtraPic`。此入口只取完整插画，不读取预裁头像。完整牌缺图时沿用原生 `GeneralCardModel.frontSkin`，其他扩展仍按各自附加目录取图。
- Qt 6.10.0 下，旧实现的延迟委托在首屏和 150 毫秒后重建绑定时可能露出原生势力字，导致隐士出现“群”、多势力武将重复显示前两个势力。现在固定绑定原生图片的可见性。[选将离屏测试](../../../scripts/check_general_selection_ui.py)在创建时、发动〖任我〗后和延迟刷新后读取实际可见的图标，覆盖六名隐士、张燕、刘氏、李严、华佗和换牌后恢复单、双势力的情形。
- 主桌面原生 `Photo` 按主副将各自公开的程序 ID 持续绑定图片源，沿用原生遮罩。双将同屏时，[PortraitFraming.js](../../../pkg/qiao_mode/qml/PortraitFraming.js) 按每侧实际加载的插画 ID 选择取景方式。单人图在 250×292 原图上用 `sourceClipRect` 取指定横坐标为中心的 92×292 区域，等比铺满 51.5×166 的半幅。多人武将牌由 [MultiPortrait.qml](../../../pkg/qiao_mode/qml/MultiPortrait.qml) 在原生图片节点内按 103×332 布局，对同一原图分别定位和缩放，按斜线分为两段或三段。双人图上段取原图较高的人物，右上配正斜率，左上配负斜率，取景中心同时保留横向侧重。例如颜良&文丑的红甲人物在右上、蓝甲人物在左下，杨艳&杨芷原图左侧人物也在下段。更换插画时需复核对应坐标，尤其注意顶部昵称与副将姓名。
- 原生 `PhotoBase` 的图片父层隐藏，遮罩从该层取图。斜切段用 `ShaderEffectSource` 显式采样后旋转，末段直接画在原生图层内。[离屏回归](../../../scripts/check_free_assign_ui.py)在副将暗置时明置陈武&董袭，检查遮罩图源中分隔线左、中、右三处的实际像素。
- 多人头像用 `SkinBank.getGeneralExtraPic` 按实际插画 ID 查询 [portraitTop/](../../../image/generals/portraitTop) 中的可选增强图。杨奉&韩暹两版共用取景和增强图。仅首段在加载成功时覆盖原画，缺图或加载失败时沿用原画。单将、未配置的图片、暗将牌背、资源包及 `dual/` 专图保留原生取景。Qt 6.10 退出旧的客将图条件绑定时可能残留上一张正面，因此暗将占位显式加载牌背。桌面 `Photo` 隐藏额外的武将牌徽记，原生角色势力标与弹窗中的牌面徽记各按原有显示入口处理。本人的私密武将牌从右键详情查看。
- 配将、重抽资格和赐的转交分组读取服务端的本局允许势力。非野心家牌面绘制只显示本局可用势力；野心家牌的势力字与边框仍为“野”和暗紫色（`#5a2b73`，与晋的紫色区分）。所有武将牌均按同一势力列表绘制边框。无可用势力及暗将牌背均不绘制势力边框。
- 局内已知武将的可用势力为空时，`GuestCardAppearance` 让原生牌面借用群的灰色阴阳鱼贴图，并隐藏原生势力字。可用势力列表仍为空。离屏专项使用原生 `GeneralCardItem` 将同一张呼延氏从汉、晋切到全禁再恢复，每次检查实际显示的势力字、边框、阴阳鱼贴图加载状态和可见半片数。
- `python scripts/check_free_assign_ui.py` 验证右键及长按换将、原势力仍允许时只换图、主势力全禁时同时换图和势力标识，以及关闭开关时还原。专项同时检查图鉴列表、详情和名字链接，覆盖局内主势力及客籍禁选、野心家暗紫色及无可用势力。并核对主副将头像、角色详情牌、私看牌、赐、缩略牌和武将图牌面的公共接线。

`tests/guest_allegiance.lua` 以与孟达同类的双主势力测试武将核对部分禁选后的两条配将路径、实际选将回复、两种入场身份及纯客籍重抽请求，并覆盖连续重抽、两人重抽、补发失败保留原候选、阵势包登记和孙策与朱儁的选将请求。`tests/standard_generals.lua` 覆盖标准包客将登记与解析。实机、联机与重连的当前验收范围见[开发状态](../status.md#最近验证记录)。
