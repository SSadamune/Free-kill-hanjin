# 图片资源保存规范

本页依据项目锁定的新月杀 v0.5.25 源码规定图片与音效资源的保存、命名和发布方式，是开发规范。升级引擎后须重新核对相关入口。

## 默认图片

运行时从 `packages/ziqiao_hanjin/` 查找资源。外部专栏归档保留原始编号和路径，[资料导入脚本](../../scripts/import_general_metadata.py)在读取时转换编号及文件名，并对照原始哈希校验插画。

默认图片按实际程序 ID 放在引擎固定目录，构建与开发同步保持源码相对路径，不做图片改名或额外路径映射。

| 用途 | 路径示例 |
| --- | --- |
| 武将插画 | `image/generals/ziqiao_heg__han001.jpg` |
| 翼从插画 | `image/generals/ziqiao_heg__retinue_niujin.jpg` |
| 卡牌正面 | `image/card/ziqiao__slash.png` |
| 装备图标 | `image/card/equipIcon/ziqiao__axe.png` |
| 延时锦囊图标 | `image/card/delayedTrick/ziqiao__indulgence.png` |
| 头像标记图标 | `image/mark/@!!ziqiao_dianhou.png`、`image/mark/ziqiao_edict.png` |

依据是 `Fk/Base/SkinBank.qml` 的 `getGeneralPicture`、`getCardPicture`、`getEquipIcon`、`getDelayedTrickPicture` 和 `getMarkPic`。这些入口按固定目录与程序 ID 查找文件，不递归搜索分包目录。正式武将使用 `ziqiao_heg__` 前缀，其中 `heg__` 片段用于命中引擎的国战体力显示；技能、卡牌、标记、分包和模式 ID 使用 `ziqiao` 命名空间，技能和卡牌以 `ziqiao__` 开头。扩展注册名与目录名均为 `ziqiao_hanjin`。

## 独立武将版本

普通版、君主版和野心家版按项目设计分别注册为独立武将，各自拥有程序 ID、技能与默认插画。每个版本的图片均保存为 `image/generals/<该版本的程序ID>.jpg`。设计编号中的 `em`、`am` 沿用汉晋既有含义；实际图片文件名取已注册的完整程序 ID，不仅凭设计编号推测或创建武将版本。

分包和多势力属于正式内容数据，默认图片目录不重复表达这些分类。不得仅为图片命名或换图修改武将 ID。

## 客将默认插画

汉晋客将插画放在 `image/generals/`，沿用武将程序 ID 中双下划线后的完整编号。只把前缀换成 `ziqiao_guest__`，保留版本标记、下划线和字母后缀。以刘夫人为例，普通图和客将图各一份。

| 用途 | 文件 |
| --- | --- |
| 普通插画 | [`ziqiao_heg__qun234.jpg`](../../image/generals/ziqiao_heg__qun234.jpg) |
| 客将完整插画 | [`ziqiao_guest__qun234.jpg`](../../image/generals/ziqiao_guest__qun234.jpg) |

`ziqiao_guest__<编号>` 只用于图片和个人头像。武将登记、客籍和技能继续使用原武将 ID。默认只维护这一张 JPEG，不建客将子目录，不复制整图作为头像，不在构建时改名。旧版资源包如有自定义客将图，也要迁移到新文件名。

图鉴和对局通过 [GuestIllustration.js](../../pkg/ziqiao_mode/qml/GuestIllustration.js) 调用 `SkinBank.getGeneralExtraPic("ziqiao_guest__qun234", "")`。空目录参数指向武将插画根目录，缺图时可保留普通插画。何时换图见[显示行为](guest-illustrations.md#显示行为)。

### 多人武将的对局头像

[上段增强图](../../image/generals/portraitTop)用于双将同屏时多人武将牌最上方的人物，也供个人头像生成脚本取景。文件名沿用实际插画 ID，杨奉&韩暹两版原图相同，共用普通版增强图。更换完整插画时同步检查[分段取景](implementation/guest-factions.md#客将插画)和增强图是否仍然匹配。

本批用内置图像生成工具参考原画重绘客张虎&乐綝、普通和客将两版袁谭&袁尚&袁熙、杨奉&韩暹的上段人物，补齐画外轮廓或改善小脸细节。用 System.Drawing 高质量双三次插值等比缩至宽 256 像素，按 JPEG 质量 95 保存。保留原有完整插画和对局取景坐标。

### 客将个人头像

玩家输入图片文件名去掉 `.jpg` 后的 ID。编号仅用英文字母、数字和下划线，含前缀的头像 ID 最长 64 个字符。大厅和等候室默认从完整插画裁取头像区域。原生头像框会切掉人脸、使五官紧贴边缘或漏掉多人武将中的角色时，使用[单独取景的头像](../../image/generals/avatar)。普通、客将和翼从插画按各自文件名取图。

[坐标表](../../scripts/avatar_crops.csv)中的 `x,y,size` 是原图上正方形取景框的左上角和边长，单位为像素。生成时等比缩至 128×128。多人头像按同一 ID 的行序从左到右拼接。首行铺底，后续行用 `top,bottom` 指定分隔线在头像上、下边缘的横坐标，覆盖线右侧的区域。`detail` 留空时使用完整插画，填写 ID 时取 `portraitTop/` 内的对应图。只有被其他分段遮住的部分允许越界。

更换插画后，在 Windows 上运行 `./scripts/build_avatars.ps1 -Id ziqiao_guest__wei007` 重建指定头像，省略 `-Id` 则重建整表。检查大厅尺寸下的眼睛、嘴和多人位置。脚本与表均不随安装包分发。

`python scripts/verify_image_assets.py` 按前缀区分本批普通图和客将图，检查编号格式、旧目录残留及标准包登记覆盖。安装包按[发布指南](environment.md#构建用户安装包)核对文件路径与字节，验证范围见[开发状态](status.md#图片资源保存)。

## 音效资源

音效源码放在项目根 `audio/`，构建和开发同步按相对路径复制到 `packages/ziqiao_hanjin/audio/`。本页记录引擎接口约定，不代表已有音频或完成播放验收；资源与构建现状见[开发状态](status.md)。

锁定引擎的查找入口如下（`Fk/Base/SkinBank.qml` 与 `ltk/server/`）：

| 用途 | 包内目录 | 命名 |
| --- | --- | --- |
| 技能语音 | `audio/skill/` | `<技能骨架名>_<武将程序ID>.mp3` 或 `<技能骨架名>_<武将程序ID>1.mp3`；通用回退 `<技能骨架名>.mp3` 或 `<技能骨架名>1.mp3` |
| 阵亡语音 | `audio/death/` | `<武将程序ID>.mp3` |
| 胜利语音 | `audio/win/` | `<武将程序ID>.mp3` |
| 卡牌语音 | `audio/card/male/`、`audio/card/female/` | `<牌名>.mp3`；装备通用音由引擎根目录 `audio/card/common/weapon|armor|horse` 提供 |

技能发动时 `ltk/server/events/skill.lua` 调用 `player:broadcastSkillInvoke(skeleton.name, audio_index)`；客户端先试武将专属名，再试技能通用名，`SkinBank.getAudio` 对每个名称依次检查无编号 `.mp3` 与 `1.mp3`，查找阶段不要求无编号文件存在。`audio_index = 0` 不播放，未设置时按 -1（随机）处理。

详情页 `GeneralDetailPage.qml` 从 i=0 开始枚举：i=0 缺失时不终止，继续查 1；i≥1 遇到首个缺失才停止。更高编号如何拼入实际播放路径由 `Backend.playSound(path, idx)` 交给原生端；当前源码检出未含 C++ 层，未核对编号后缀与跳号行为。

非装备卡牌的使用语音由 `ltk/server/events/usecard.lua` 按 `packages/<扩展名>/audio/card/<male|female>/<牌名>.mp3` 查找；装备通用音使用引擎 `./audio/card/common/`。特殊牌技能可以直接调用 `room:broadcastPlaySound("./packages/ziqiao_hanjin/audio/card/<名称>")`，客户端 `SkinBank.getAudioByPath` 会补 `.mp3` 再播放；项目 `pkg/ziqiao_cards/skills/halberd.lua` 目前复用 `standard_cards` 的方天画戟音效。

新增语音前先确认技能骨架名、武将程序 ID 和真实触发入口，不要照搬或猜测文件名。音效格式、码率、音量、裁剪和编号数量按用户素材与目标要求处理，项目未规定通用参数。找不到对应引擎接口或原生实现时，明确记录未核对边界。

## 资料来源与维护

正式武将列表、编号、版本与分包由本项目维护的数据和已确认设计决定，当前标准包见 `pkg/ziqiao_generals/data/standard.lua` 与[标准武将资料](../rules/standard-generals.md)。外部参考的 `heroes.json`（本仓库未收录）不是正式编号、分包或构建的规范来源。

新增图片或音效先确认实际程序 ID、用途和引擎入口；缺少素材时索取原材料，不自行生成或复制占位。图片格式应符合对应入口，不能直接改扩展名冒充格式转换；迁移原稿时保持文件字节不变，按目标要求转换时另行记录来源与参数，并核对安装包路径。

构建使用 `python scripts/build_release.py`，开发同步使用 `scripts/dev.ps1`，均按原相对路径复制。同步只覆盖对应文件，删除或改名后须核对开发副本旧文件；原稿只在源码中维护。

资源调整按风险核对路径和字节；新增状态换图时另验客户端及运行时行为。静态路径检查不代替实际显示验收，最新结果见[开发状态](status.md)。`python scripts/verify_image_assets.py` 的默认模式只针对当前图片批次，数量、规格与 90／51／14 路径覆盖不代表未来素材的通用验收标准；`--release` 按当前发布集合核对 ZIP 路径与逐文件字节，可用于包含图片、音效的安装包，但不做音频解码或播放。
