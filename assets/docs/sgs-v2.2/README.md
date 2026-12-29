# 《三国杀官方规则集 V2.2》全文转写

**查阅方式**　从[分卷目录](#分卷目录)进入原书，或按[术语与流程](#术语与流程)、[游戏牌](#游戏牌)、[武将牌](#武将牌)查找。各页均有独立锚点和可展开的扫描图。编写汉晋条文时，另见[写法规范草案](../../../docs/rulebook/writing-guide.md)。

**校对状态**　这是用户提供的扫描本的 OCR 转写稿。覆盖封面至后记，按 PDF 顺序编号 001–801。识别后对照页图重排了第一章表格、第五章花色点数表，校读了部分术语、技能名、符号和例文。尚未逐字校完。引用前请展开该页扫描图，尤其核对否定词、数字、时机、括号和消耗分界。文字与图像不一致时，以原件为准。

## 版本与转写说明

- 本地原件为 `assets/docs/三国杀官方规则集V2.2.pdf`，180,169,926 字节，SHA-256 为 `241f27563a3c588275f82e00a2618c03e5d52ab3e9a11e228857fa513c7ac57a`。V2.2 沿用文件名。[封面与版权页](00-front.md#p001)题《三国杀游戏机制的创建与研究》，凌天翼著，杭州游卡网络技术有限公司出版发行，2018 年 12 月第二版。[前言](00-front.md#p008)说明了书名的变更。
- 原件逐页为 JPEG 扫描图。正文用 RapidOCR 识别，合并印刷换行，去除重复页眉、页脚和装饰字样。分卷名、页码标题、索引、导航、Markdown 强调与折叠栏由转写时添加。书中多栏或跨页的句子请结合上下页阅读。
- 书签用于辅助定位。以正文校正了部分错位，如“→”在第 49 页、【飞龙夺凤】在第 183 页、武将牌从第 216 页开始。索引按正文和书签整理，未把失效书签补作原文。武将名后的链接指向该条的起始页，同名的不同版本及皮肤可能在后续页。
- 表格中合并的格子按行展开或合并小计，图标用文字或花色符号表示。部分图表、阵营图标、勾玉、阴阳鱼、版本徽记、插画、皮肤及署名的完整排列保留在页图中。个别字形原图即为缺字框。页图按原分辨率转存为 WebP（质量 46），方便在仓库对读，未收录大体积 PDF。
- 原书涵盖多种模式，原例和作者按语均保留其语境。本资料与[另一份外部规则副本](../rules/README.md)分别登记。汉晋条文查阅[规则集底稿](../../../rulebook/README.md)，项目裁定查阅[设计与裁定规范](../../../docs/rules/README.md)。

## 分卷目录

| PDF 页 | 分卷 | 入口 |
| --- | --- | --- |
| 001–009 | [卷首](00-front.md) | [封面](00-front.md#p001)、[版权信息](00-front.md#p002)、[代序一](00-front.md#p003)、[代序二](00-front.md#p004)、[前言](00-front.md#p007)、[图例](00-front.md#p009) |
| 010–019 | [第一章　游戏资料](01-data.md) | [本章提要](01-data.md#p011)、[1.游戏配件](01-data.md#p012)、[2.游戏牌统计](01-data.md#p013)、[3.武将牌列表](01-data.md#p015) |
| 020–030 | [第二章　游戏规则](02-rules.md) | [本章提要](02-rules.md#p021)、[1.结算的原则](02-rules.md#p022)、[2.技能的要素](02-rules.md#p025) |
| 031–070 | [第三章　游戏用语](03-terms.md) | [本章提要](03-terms.md#p032)、[1.与牌相关的用语](03-terms.md#p033)、[2.与牌面信息相关的用语](03-terms.md#p036)、[3.与区域相关的用语](03-terms.md#p038)、[4.与数值相关的用语](03-terms.md#p042)、[5.与牌面描述相关的用语](03-terms.md#p047)、[6.与游戏流程相关的用语](03-terms.md#p059)、[7. 与事件结算相关的用语](03-terms.md#p061)、[8.与操作游戏牌相关的用语](03-terms.md#p063)、[9.与操作武将牌相关的用语](03-terms.md#p068) |
| 071–084 | [第四章　游戏流程 · 各模式](04-modes.md) | [本章提要](04-modes.md#p072)、[1.各模式的游戏流程](04-modes.md#p073) |
| 085–121 | [第四章　游戏流程 · 各类事件](04-events.md) | [2.各类事件的结算流程](04-events.md#p085) |
| 122–134 | [第五章　游戏卡牌 · 提要、身份牌与体力牌](05-intro.md) | [本章提要](05-intro.md#p123)、[1.身份牌](05-intro.md#p126)、[2.体力牌](05-intro.md#p133) |
| 135–179 | [第五章　游戏卡牌 · 基本牌与锦囊牌](05-cards.md) | [3.游戏牌](05-cards.md#p135) |
| 180–215 | [第五章　游戏卡牌 · 装备牌](05-equipment.md) | [【雌雄双股剑】](05-equipment.md#p180)起 |
| 216–224 | [第五章　武将牌 · B](05-generals-b.md) | [鲍三娘](05-generals-b.md#p216) 至 [步骘](05-generals-b.md#p223) |
| 225–284 | [第五章　武将牌 · C](05-generals-c.md) | [蔡夫人](05-generals-c.md#p225) 至 [崔琰&毛玠](05-generals-c.md#p284) |
| 285–309 | [第五章　武将牌 · D](05-generals-d.md) | [大乔](05-generals-d.md#p285) 至 [杜畿](05-generals-d.md#p309) |
| 310–316 | [第五章　武将牌 · F](05-generals-f.md) | [法正](05-generals-f.md#p310) 至 [伏完](05-generals-f.md#p315) |
| 317–363 | [第五章　武将牌 · G](05-generals-g.md) | [甘夫人](05-generals-g.md#p317) 至 [郭图&逢纪](05-generals-g.md#p362) |
| 364–400 | [第五章　武将牌 · H](05-generals-h.md) | [韩当](05-generals-h.md#p364) 至 [黄忠](05-generals-h.md#p399) |
| 401–419 | [第五章　武将牌 · J](05-generals-j.md) | [嵇康](05-generals-j.md#p401) 至 [沮授](05-generals-j.md#p418) |
| 420–425 | [第五章　武将牌 · K](05-generals-k.md) | [阚泽](05-generals-k.md#p420) 至 [蒯越&蒯良](05-generals-k.md#p424) |
| 426–500 | [第五章　武将牌 · L](05-generals-l.md) | [李典](05-generals-l.md#p426) 至 [吕虔](05-generals-l.md#p500) |
| 501–530 | [第五章　武将牌 · M](05-generals-m.md) | [马超](05-generals-m.md#p501) 至 [糜竺](05-generals-m.md#p529) |
| 531–533 | [第五章　武将牌 · N](05-generals-n.md) | [牛辅&董翓](05-generals-n.md#p531) 至 [牛金](05-generals-n.md#p532) |
| 534–547 | [第五章　武将牌 · P](05-generals-p.md) | [潘凤](05-generals-p.md#p534) 至 [庞统](05-generals-p.md#p545) |
| 548–552 | [第五章　武将牌 · Q](05-generals-q.md) | [秦宓](05-generals-q.md#p548) 至 [全琮](05-generals-q.md#p551) |
| 553–596 | [第五章　武将牌 · S](05-generals-s.md) | [沙摩柯](05-generals-s.md#p553) 至 [孙资&刘放](05-generals-s.md#p596) |
| 597–604 | [第五章　武将牌 · T](05-generals-t.md) | [蹋顿](05-generals-t.md#p597) 至 [田丰](05-generals-t.md#p603) |
| 605–628 | [第五章　武将牌 · W](05-generals-w.md) | [王粲](05-generals-w.md#p605) 至 [兀突骨](05-generals-w.md#p627) |
| 629–670 | [第五章　武将牌 · X](05-generals-x.md) | [戏志才](05-generals-x.md#p629) 至 [荀彧](05-generals-x.md#p669) |
| 671–697 | [第五章　武将牌 · Y](05-generals-y.md) | [严白虎](05-generals-y.md#p671) 至 [乐进](05-generals-y.md#p696) |
| 698–799 | [第五章　武将牌 · Z](05-generals-z.md) | [臧霸](05-generals-z.md#p698) 至 [左慈](05-generals-z.md#p798) |
| 800–800 | [第五章　武将牌 · 其他](05-generals-others.md) | [Caesar](05-generals-others.md#p800) |
| 801–801 | [后记](06-end.md) | [后记](06-end.md#p801) |

## 术语与流程

- [1.结算的原则（22）](02-rules.md#p022)
  - [1.1 解决效果相互冲突的原则（22）](02-rules.md#p022)
  - [1.2 解决结算顺序的原则（22）](02-rules.md#p022)
- [2.技能的要素（25）](02-rules.md#p025)
  - [专题一：然而“锁定技”并没有什么卵用（26）](02-rules.md#p026)
  - [专题二：技能与效果的分类（27）](02-rules.md#p027)
- [33](03-terms.md#p033)　1.与牌相关的用语、身份牌、武将牌
- [34](03-terms.md#p034)　体力牌、游戏牌、衍生牌、基本牌、装备牌
- [35](03-terms.md#p035)　锦囊牌、实体/虚拟牌
- [36](03-terms.md#p036)　2.与牌面信息相关的用语、花色、颜色、点数初值、姓名、性别、势力
- [37](03-terms.md#p037)　技能、珠联璧合
- [38](03-terms.md#p038)　3.与区域相关的用语、区域
- [39](03-terms.md#p039)　牌堆、弃牌堆、武将牌堆、处理区、手牌区、武器区、防具区、进攻坐骑区、防御坐骑区、特殊坐骑区
- [40](03-terms.md#p040)　宝物区、装备区、判定区、角色的区域、武将牌上、武将牌旁、仓廪、府库
- [41](03-terms.md#p041)　维系区域、废除&lt;一个区域&gt;、恢复&lt;一个区域&gt;
- [42](03-terms.md#p042)　4.与数值相关的用语、体力上限、体力值、已损失的体力值、体力、手牌上限
- [43](03-terms.md#p043)　伤害值基数、回复值基数、距离
- [44](03-terms.md#p044)　攻击范围、X、Y、Z……、&lt;数值X&gt;与&lt;数值Y&gt;之差、等量的……、…的势力/角色数、&lt;一个数值&gt;最大/小
- [45](03-terms.md#p045)　&lt;一个数值X&gt;的一半、至多/少X、任意数量、额定摸牌数、玩家数、目标对应的角色数、游戏牌ID
- [46](03-terms.md#p046)　点数
- [47](03-terms.md#p047)　5.与牌面描述相关的用语、锁定技、限定技、觉醒技、主公技、&lt;角色&gt;的&lt;·（与区域无关的限制条件）牌&gt;
- [48](03-terms.md#p048)　可、〖〗、【】、“”、{}、/、▶、▷
- [49](03-terms.md#p049)　→、转移、依次&lt;操作&gt;&lt;X&gt;张……牌
- [50](03-terms.md#p050)　此牌、需、须、并、扣减体力、使用/打出者
- [51](03-terms.md#p051)　来源、渠道、普通/属性伤害、连环伤害
- [52](03-terms.md#p052)　已/未受伤、&lt;一名角色&gt;回复&lt;X&gt;点体力、&lt;一名角色&gt;将体力回复至&lt;X&gt;点、选择：1.……2.……、A令B、另一名角色、你、其他角色
- [53](03-terms.md#p053)　&lt;一张牌&gt;的目标、以此法/未以此法、可见、杀死、&lt;多名角色&gt;各&lt;执行一个操作&gt;、主/副将技、相邻、围攻、队列、大势力、小势力
- [54](03-terms.md#p054)　不计入距离的计算、不计入座次的计算、阵法技、阵法召唤
- [57](03-terms.md#p057)　&lt;X名角色&gt;也成为&lt;一张牌&gt;的目标、因&lt;执行一个操作&gt;/因&lt;一名角色&gt;&lt;执行一个操作&gt;、奥秘技、牌堆里的第X张&lt;一张牌&gt;、军令、失去&lt;一名角色的&gt;所有武将技能、转化
- [58](03-terms.md#p058)　造成（或受到）……点普通/火焰/雷电伤害
- [59](03-terms.md#p059)　6.与游戏流程相关的用语、回合、上/下家
- [60](03-terms.md#p060)　阶段、终止……流程/回合、角色、结束……流程/回合
- [61](03-terms.md#p061)　7.与事件结算相关的用语、事件、响应、结算、时机、流程、无效、取消
- [62](03-terms.md#p062)　无视、防止、起点
- [63](03-terms.md#p063)　8.与操作游戏牌相关的用语、移至&lt;一个区域&gt;、使用、打出、&lt;一名角色&gt;能如手牌般使用或打出&lt;牌A&gt;、重铸、置于/入
- [64](03-terms.md#p064)　扣置于/入、弃置、弃、视为、&lt;角色A&gt;将……牌交给&lt;角色B&gt;
- [65](03-terms.md#p065)　拼点、摸……张牌、将&lt;牌&gt;弃置至&lt;X&gt;张、将&lt;牌&gt;补至&lt;X&gt;张、观看、展示、亮出
- [66](03-terms.md#p066)　交换、获得&lt;牌&gt;、得到、失去&lt;牌&gt;/&lt;手牌&gt;/&lt;装备区里的牌&gt;
- [67](03-terms.md#p067)　判定、&lt;一名角色&gt;&lt;操作&gt;……所有&lt;……牌&gt;、连横、&lt;一名角色&gt;&lt;操作&gt;（对应的实体牌为）牌堆/弃牌堆里的&lt;一张……牌&gt;、洗牌
- [68](03-terms.md#p068)　9.与操作武将牌相关的用语、横置、重置、连环状态
- [69](03-terms.md#p069)　翻面、复原、明置、暗置、叠置
- [70](03-terms.md#p070)　移除、变更
- [1.各模式的游戏流程（73）](04-modes.md#p073)
  - [1.1 身份模式（73）](04-modes.md#p073)
  - [1.2 1v1模式（81）](04-modes.md#p081)
  - [1.3 3v3模式（82）](04-modes.md#p082)
  - [1.4国战模式（84）](04-modes.md#p084)
- [2.各类事件的结算流程（85）](04-events.md#p085)
  - [2.1 技能的使用事件（85）](04-events.md#p085)
  - [2.2 需要使用牌事件（86）](04-events.md#p086)
    - [专题三：一张牌能被使用的条件（87）](04-events.md#p087)
    - [专题四：合法使用牌（89）](04-events.md#p089)
  - [2.3 牌的预使用事件（90）](04-events.md#p090)
  - [2.4 牌的使用事件（92）](04-events.md#p092)
  - [需要打出牌事件（98）](04-events.md#p098)　原书书签编号为 2.5，正文印作 2.2。
  - [2.6 预打出事件（99）](04-events.md#p099)
  - [2.7 打出事件（101）](04-events.md#p101)
  - [2.8 拼点事件（102）](04-events.md#p102)
  - [2.9 移动事件（103）](04-events.md#p103)
  - [2.10 牌状态改变事件（108）](04-events.md#p108)
  - [2.11 判定事件（111）](04-events.md#p111)
  - [2.12 伤害事件（112）](04-events.md#p112)
  - [2.13 失去体力事件（114）](04-events.md#p114)
  - [2.14 扣减体力事件（115）](04-events.md#p115)
  - [2.15 回复体力事件（116）](04-events.md#p116)
  - [2.16 减体力上限事件（117）](04-events.md#p117)
  - [2.17 加体力上限事件（118）](04-events.md#p118)
  - [2.18 濒死事件（119）](04-events.md#p119)
  - [2.19 死亡事件（120）](04-events.md#p120)

## 游戏牌

**身份牌与体力牌**　[【主公】](05-intro.md#p126)　[【忠臣】](05-intro.md#p127)　[【反贼】](05-intro.md#p128)　[【内奸】](05-intro.md#p129)　[【主帅】](05-intro.md#p130)　[【前锋】](05-intro.md#p131)　[【野心家】](05-intro.md#p132)　[【勾玉】](05-intro.md#p133)　[【阴阳鱼】](05-intro.md#p134)

**基本牌**　[【杀】](05-cards.md#p135)　[【闪】](05-cards.md#p137)　[【桃】](05-cards.md#p138)　[【酒】](05-cards.md#p139)

**锦囊牌**　[【兵粮寸断】](05-cards.md#p140)　[【草木皆兵】](05-cards.md#p141)　[【敕令】](05-cards.md#p142)　[【调虎离山】](05-cards.md#p143)　[【斗转星移】](05-cards.md#p144)　[【浮雷】](05-cards.md#p145)　[【过河拆桥】](05-cards.md#p146)　[【火攻】](05-cards.md#p147)　[【火烧连营】](05-cards.md#p148)　[【借刀杀人】](05-cards.md#p149)　[【金蝉脱壳】](05-cards.md#p150)　[【决斗】](05-cards.md#p151)　[【乐不思蜀】](05-cards.md#p152)　[【李代桃僵】](05-cards.md#p153)　[【联军盛宴】](05-cards.md#p154)　[【勠力同心】](05-cards.md#p155)　[【美人计】](05-cards.md#p156)　[【南蛮入侵】](05-cards.md#p157)　[【弃甲曳兵】](05-cards.md#p158)　[【闪电】](05-cards.md#p159)　[【声东击西】](05-cards.md#p160)　[【水淹七军】](05-cards.md#p161)　[【顺手牵羊】](05-cards.md#p162)　[【桃园结义】](05-cards.md#p163)　[【铁索连环】](05-cards.md#p164)　[【偷梁换柱】](05-cards.md#p165)　[【屯粮】](05-cards.md#p166)　[【万箭齐发】](05-cards.md#p167)　[【文和乱武】](05-cards.md#p168)　[【无懈可击】](05-cards.md#p169)　[【无中生有】](05-cards.md#p171)　[【五谷丰登】](05-cards.md#p172)　[【笑里藏刀】](05-cards.md#p173)　[【挟天子以令诸侯】](05-cards.md#p174)　[【以逸待劳】](05-cards.md#p175)　[【援军】](05-cards.md#p176)　[【远交近攻】](05-cards.md#p177)　[【增兵减灶】](05-cards.md#p178)　[【知己知彼】](05-cards.md#p179)

**装备牌**　[【雌雄双股剑】](05-equipment.md#p180)　[【方天画戟】](05-equipment.md#p181)　[【飞龙夺凤】](05-equipment.md#p183)　[【古锭刀】](05-equipment.md#p184)　[【贯石斧】](05-equipment.md#p185)　[【寒冰剑】](05-equipment.md#p186)　[【连弩】](05-equipment.md#p187)　[【霹雳车】](05-equipment.md#p188)　[【七宝刀】](05-equipment.md#p189)　[【麒麟弓】](05-equipment.md#p190)　[【青釭剑】](05-equipment.md#p191)　[【青龙偃月刀】](05-equipment.md#p193)　[【三尖两刃刀】](05-equipment.md#p195)　[【吴六剑】](05-equipment.md#p196)　[【银月枪】](05-equipment.md#p197)　[【丈八蛇矛】](05-equipment.md#p198)　[【诸葛连弩】](05-equipment.md#p199)　[【朱雀羽扇】](05-equipment.md#p200)　[【衠钢槊】](05-equipment.md#p201)　[【八卦阵】](05-equipment.md#p202)　[【白银狮子】](05-equipment.md#p203)　[【护心镜】](05-equipment.md#p204)　[【烂银甲】](05-equipment.md#p205)　[【明光铠】](05-equipment.md#p206)　[【仁王盾】](05-equipment.md#p207)　[【太平要术】](05-equipment.md#p208)　[【藤甲】](05-equipment.md#p209)　[【进攻坐骑】](05-equipment.md#p210)　[【防御坐骑】](05-equipment.md#p211)　[【木牛流马】](05-equipment.md#p212)　[【玉玺】](05-equipment.md#p213)　[【定澜夜明珠】](05-equipment.md#p214)　[【六龙骖驾】](05-equipment.md#p215)

## 武将牌

**B**　[鲍三娘](05-generals-b.md#p216)　[卑弥呼](05-generals-b.md#p218)　[卞夫人](05-generals-b.md#p220)　[步练师](05-generals-b.md#p221)　[步骘](05-generals-b.md#p223)

**C**　[蔡夫人](05-generals-c.md#p225)　[蔡文姬](05-generals-c.md#p227)　[蔡邕](05-generals-c.md#p231)　[曹昂](05-generals-c.md#p233)　[曹操](05-generals-c.md#p235)　[曹冲](05-generals-c.md#p243)　[曹纯](05-generals-c.md#p245)　[曹洪](05-generals-c.md#p246)　[曹节](05-generals-c.md#p249)　[曹丕](05-generals-c.md#p251)　[曹仁](05-generals-c.md#p253)　[曹叡](05-generals-c.md#p257)　[曹休](05-generals-c.md#p259)　[曹彰](05-generals-c.md#p261)　[曹真](05-generals-c.md#p263)　[曹植](05-generals-c.md#p265)　[岑昏](05-generals-c.md#p267)　[陈到](05-generals-c.md#p269)　[陈宫](05-generals-c.md#p270)　[陈琳](05-generals-c.md#p272)　[陈群](05-generals-c.md#p274)　[陈武&董袭](05-generals-c.md#p276)　[程普](05-generals-c.md#p278)　[程昱](05-generals-c.md#p280)　[淳于琼](05-generals-c.md#p282)　[崔琰](05-generals-c.md#p283)　[崔琰&毛玠](05-generals-c.md#p284)

**D**　[大乔](05-generals-d.md#p285)　[大乔&小乔](05-generals-d.md#p289)　[邓艾](05-generals-d.md#p291)　[典韦](05-generals-d.md#p293)　[貂蝉](05-generals-d.md#p295)　[丁奉](05-generals-d.md#p300)　[董白](05-generals-d.md#p302)　[董越](05-generals-d.md#p304)　[董允](05-generals-d.md#p305)　[董卓](05-generals-d.md#p307)　[杜畿](05-generals-d.md#p309)

**F**　[法正](05-generals-f.md#p310)　[樊稠](05-generals-f.md#p312)　[伏皇后](05-generals-f.md#p313)　[伏完](05-generals-f.md#p315)

**G**　[甘夫人](05-generals-g.md#p317)　[甘宁](05-generals-g.md#p319)　[高览](05-generals-g.md#p324)　[高顺](05-generals-g.md#p325)　[公孙渊](05-generals-g.md#p327)　[公孙瓒](05-generals-g.md#p329)　[顾雍](05-generals-g.md#p333)　[关平](05-generals-g.md#p335)　[关索](05-generals-g.md#p337)　[关兴&张苞](05-generals-g.md#p339)　[关银屏](05-generals-g.md#p341)　[关羽](05-generals-g.md#p343)　[毌丘俭](05-generals-g.md#p351)　[郭淮](05-generals-g.md#p352)　[郭皇后](05-generals-g.md#p354)　[郭嘉](05-generals-g.md#p356)　[郭汜](05-generals-g.md#p360)　[郭图&逢纪](05-generals-g.md#p362)

**H**　[韩当](05-generals-h.md#p364)　[韩浩&史涣](05-generals-h.md#p366)　[韩遂](05-generals-h.md#p368)　[郝昭](05-generals-h.md#p370)　[何进](05-generals-h.md#p372)　[何太后](05-generals-h.md#p374)　[贺齐](05-generals-h.md#p376)　[华佗](05-generals-h.md#p377)　[华雄](05-generals-h.md#p381)　[皇甫嵩](05-generals-h.md#p386)　[黄盖](05-generals-h.md#p387)　[黄皓](05-generals-h.md#p391)　[黄权](05-generals-h.md#p393)　[黄月英](05-generals-h.md#p394)　[黄忠](05-generals-h.md#p399)

**J**　[嵇康](05-generals-j.md#p401)　[纪灵](05-generals-j.md#p403)　[贾诩](05-generals-j.md#p405)　[简雍](05-generals-j.md#p410)　[姜维](05-generals-j.md#p412)　[蒋钦](05-generals-j.md#p416)　[蒋琬&费祎](05-generals-j.md#p417)　[沮授](05-generals-j.md#p418)

**K**　[阚泽](05-generals-k.md#p420)　[孔融](05-generals-k.md#p422)　[蒯越&蒯良](05-generals-k.md#p424)

**L**　[李典](05-generals-l.md#p426)　[李丰](05-generals-l.md#p428)　[李傕](05-generals-l.md#p429)　[李傕&郭汜](05-generals-l.md#p431)　[李儒](05-generals-l.md#p432)　[李通](05-generals-l.md#p434)　[李严](05-generals-l.md#p436)　[廖化](05-generals-l.md#p438)　[灵雎](05-generals-l.md#p440)　[凌操](05-generals-l.md#p442)　[凌统](05-generals-l.md#p444)　[刘备](05-generals-l.md#p446)　[刘表](05-generals-l.md#p452)　[刘谌](05-generals-l.md#p454)　[刘封](05-generals-l.md#p456)　[刘琦](05-generals-l.md#p458)　[刘禅](05-generals-l.md#p460)　[刘协](05-generals-l.md#p462)　[刘焉](05-generals-l.md#p464)　[刘繇](05-generals-l.md#p466)　[刘晔](05-generals-l.md#p467)　[刘虞](05-generals-l.md#p468)　[留赞](05-generals-l.md#p469)　[卢植](05-generals-l.md#p471)　[鲁肃](05-generals-l.md#p472)　[鲁芝](05-generals-l.md#p474)　[陆绩](05-generals-l.md#p475)　[陆抗](05-generals-l.md#p476)　[陆逊](05-generals-l.md#p477)　[吕布](05-generals-l.md#p482)　[吕岱](05-generals-l.md#p492)　[吕范](05-generals-l.md#p493)　[吕蒙](05-generals-l.md#p494)　[吕虔](05-generals-l.md#p500)

**M**　[马超](05-generals-m.md#p501)　[马岱](05-generals-m.md#p507)　[马良](05-generals-m.md#p510)　[马谡](05-generals-m.md#p512)　[马腾](05-generals-m.md#p515)　[马云騄](05-generals-m.md#p517)　[马忠](05-generals-m.md#p519)　[满宠](05-generals-m.md#p521)　[孟获](05-generals-m.md#p523)　[祢衡](05-generals-m.md#p525)　[糜夫人](05-generals-m.md#p527)　[糜竺](05-generals-m.md#p529)

**N**　[牛辅&董翓](05-generals-n.md#p531)　[牛金](05-generals-n.md#p532)

**P**　[潘凤](05-generals-p.md#p534)　[潘濬](05-generals-p.md#p536)　[潘璋&马忠](05-generals-p.md#p538)　[庞德](05-generals-p.md#p540)　[庞德公](05-generals-p.md#p544)　[庞统](05-generals-p.md#p545)

**Q**　[秦宓](05-generals-q.md#p548)　[麹义](05-generals-q.md#p550)　[全琮](05-generals-q.md#p551)

**S**　[沙摩柯](05-generals-s.md#p553)　[审配](05-generals-s.md#p554)　[士燮](05-generals-s.md#p555)　[司马徽](05-generals-s.md#p557)　[司马朗](05-generals-s.md#p559)　[司马懿](05-generals-s.md#p561)　[苏飞](05-generals-s.md#p566)　[孙策](05-generals-s.md#p567)　[孙登](05-generals-s.md#p569)　[孙皓](05-generals-s.md#p571)　[孙坚](05-generals-s.md#p573)　[孙亮](05-generals-s.md#p576)　[孙鲁班](05-generals-s.md#p577)　[孙鲁育](05-generals-s.md#p579)　[孙乾](05-generals-s.md#p581)　[孙权](05-generals-s.md#p583)　[孙茹](05-generals-s.md#p587)　[孙尚香](05-generals-s.md#p589)　[孙休](05-generals-s.md#p594)　[孙资&刘放](05-generals-s.md#p596)

**T**　[蹋顿](05-generals-t.md#p597)　[太史慈](05-generals-t.md#p598)　[唐咨](05-generals-t.md#p601)　[陶谦](05-generals-t.md#p602)　[田丰](05-generals-t.md#p603)

**W**　[王粲](05-generals-w.md#p605)　[王基](05-generals-w.md#p606)　[王朗](05-generals-w.md#p608)　[王平](05-generals-w.md#p610)　[王异](05-generals-w.md#p612)　[王允](05-generals-w.md#p614)　[魏延](05-generals-w.md#p616)　[文聘](05-generals-w.md#p618)　[吴国太](05-generals-w.md#p620)　[吴苋](05-generals-w.md#p623)　[吴懿](05-generals-w.md#p625)　[兀突骨](05-generals-w.md#p627)

**X**　[戏志才](05-generals-x.md#p629)　[夏侯霸](05-generals-x.md#p631)　[夏侯惇](05-generals-x.md#p633)　[夏侯氏](05-generals-x.md#p637)　[夏侯渊](05-generals-x.md#p639)　[小乔](05-generals-x.md#p641)　[辛宪英](05-generals-x.md#p644)　[徐晃](05-generals-x.md#p646)　[徐荣](05-generals-x.md#p648)　[徐盛](05-generals-x.md#p650)　[徐氏](05-generals-x.md#p653)　[徐庶](05-generals-x.md#p655)　[许褚](05-generals-x.md#p659)　[许攸](05-generals-x.md#p663)　[薛综](05-generals-x.md#p664)　[荀谌](05-generals-x.md#p666)　[荀攸](05-generals-x.md#p667)　[荀彧](05-generals-x.md#p669)

**Y**　[严白虎](05-generals-y.md#p671)　[严畯](05-generals-y.md#p673)　[严颜](05-generals-y.md#p674)　[颜良&文丑](05-generals-y.md#p675)　[杨修](05-generals-y.md#p677)　[于吉](05-generals-y.md#p679)　[于禁](05-generals-y.md#p682)　[虞翻](05-generals-y.md#p685)　[袁绍](05-generals-y.md#p687)　[袁术](05-generals-y.md#p689)　[乐进](05-generals-y.md#p696)

**Z**　[臧霸](05-generals-z.md#p698)　[张宝](05-generals-z.md#p700)　[张春华](05-generals-z.md#p702)　[张飞](05-generals-z.md#p704)　[张郃](05-generals-z.md#p708)　[张济](05-generals-z.md#p711)　[张角](05-generals-z.md#p713)　[张梁](05-generals-z.md#p716)　[张辽](05-generals-z.md#p717)　[张鲁](05-generals-z.md#p722)　[张嶷](05-generals-z.md#p724)　[张让](05-generals-z.md#p726)　[张任](05-generals-z.md#p728)　[张松](05-generals-z.md#p729)　[张星彩](05-generals-z.md#p731)　[张绣](05-generals-z.md#p733)　[张昭＆张纮](05-generals-z.md#p734)　[赵广&赵统](05-generals-z.md#p736)　[赵襄](05-generals-z.md#p737)　[赵云](05-generals-z.md#p739)　[甄姬](05-generals-z.md#p746)　[钟会](05-generals-z.md#p750)　[钟繇](05-generals-z.md#p752)　[周仓](05-generals-z.md#p754)　[周鲂](05-generals-z.md#p756)　[周妃](05-generals-z.md#p757)　[周泰](05-generals-z.md#p759)　[周瑜](05-generals-z.md#p761)　[朱桓](05-generals-z.md#p768)　[朱灵](05-generals-z.md#p770)　[朱然](05-generals-z.md#p771)　[朱治](05-generals-z.md#p773)　[诸葛诞](05-generals-z.md#p775)　[诸葛果](05-generals-z.md#p777)　[诸葛瑾](05-generals-z.md#p779)　[诸葛恪](05-generals-z.md#p781)　[诸葛亮](05-generals-z.md#p783)　[诸葛瞻](05-generals-z.md#p790)　[祝融](05-generals-z.md#p792)　[邹氏](05-generals-z.md#p794)　[祖茂](05-generals-z.md#p796)　[左慈](05-generals-z.md#p798)

**其他**　[Caesar](05-generals-others.md#p800)
