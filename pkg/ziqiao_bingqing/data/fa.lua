local flags = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.data.fa_flags"
return {
  generals = {
    {
      id = "ziqiao_heg__em_am_wei002_jin009", name = "司马懿", title = "狼顾九州",
      kingdom = "wild", hp = 4, gender = "male", guests = {},
      displayName = "<font color=\"#FFFF00\">野君</font>司马懿",
      skills = {
        { id = "ziqiao__skill_em_am_wei002_jin009_1", name = "嘉平", text = "君主技，你拥有“天下纷势录”。因超出其势力人数、你接替君主或你杀死君主而成为野心家的角色加入你的势力（无视势力人数上限）。" },
        { id = "ziqiao__skill_em_am_wei002_jin009_2", name = "攒势", text = "牌堆底的（3）张牌对你可见；每回合限（3）次，你可以如手牌般使用牌堆底（3）张牌中的一张牌。" },
        { id = "ziqiao__skill_em_am_wei002_jin009_3", name = "制变", text = "其他角色的回合结束时，若本回合有角色死亡，你可以令“攒势”的所有数值-1，将场上或弃牌堆的【虚妄之冕】置入装备区，获得一个额外的回合。" },
        { id = "ziqiao__tianxia_fenshilu", name = flags.ziqiao__tianxia_fenshilu, text = flags[":ziqiao__tianxia_fenshilu"] },
      },
    },
    {
      id = "ziqiao_heg__em_han003", name = "刘宏", title = "中兴不复",
      kingdom = "han", hp = 4, gender = "male", guests = {},
      displayName = "<font color=\"#FFFF00\">君</font>刘宏",
      skills = {
        { id = "ziqiao__skill_em_han003_1", name = "中平", text = "君主技，你拥有“宇内曲衡铨”。" },
        { id = "ziqiao__skill_em_han003_2", name = "宫市", text = "出牌阶段开始时和结束时，你可以将一张装备牌交给一名其他角色并展示其手牌，然后若其有【四海流钱】，你获得之。" },
        { id = "ziqiao__skill_em_han003_3", name = "革制", text = "限定技，回合开始时，你可以将一名已死亡汉势力角色的一个无标签技能加入为“宇内曲衡铨”技能卡，然后你可以移去其余任意张技能卡。" },
      },
    },
    {
      id = "ziqiao_heg__em_qun004", name = "袁绍", title = "鹰扬河朔",
      kingdom = "qun", hp = 4, gender = "male", guests = {},
      displayName = "<font color=\"#FFFF00\">君</font>袁绍",
      skills = {
        { id = "ziqiao__skill_em_qun004_1", name = "号角", text = "君主技，你拥有“八方讨贼檄”。" },
        { id = "ziqiao__skill_em_qun004_2", name = "世资", text = "锁定技，你手牌中的装备牌视为有合纵标记。当你因合纵而获得或失去【神授思召】时，发动合纵的角色多摸一张牌。" },
        { id = "ziqiao__skill_em_qun004_3", name = "军势", text = "出牌阶段开始时，若群势力是手牌数之和最大的势力，你可以于本回合获得“乱击”。" },
      },
    },
    {
      id = "ziqiao_heg__em_wu010", name = "孙策", title = "破柙的凶猘",
      kingdom = "wu", hp = 4, gender = "male", guests = {},
      displayName = "<font color=\"#FFFF00\">君</font>孙策",
      skills = {
        { id = "ziqiao__skill_em_wu010_1", name = "扫箨", text = "君主技，你拥有“惊澜开江棹”。" },
        { id = "ziqiao__skill_em_wu010_2", name = "破浪", text = "出牌阶段限一次，你可以将【飞云盖海】从场上或弃牌堆置入装备区。若此牌已处于你装备区，改为将此牌置入其他角色装备区，然后对其和你与其一条最短路径上的任意名角色各造成1点雷电伤害。" },
        { id = "ziqiao__skill_em_wu010_3", name = "争竞", text = "出牌阶段限一次，你可以用一张手牌与任意名体力各相同的角色拼点：赢者移动没赢者场上一张牌。" },
      },
    },
    {
      id = "ziqiao_heg__em_shu013", name = "刘禅", title = "仁敏的蒲牢",
      kingdom = "shu", hp = 4, gender = "male", guests = {},
      displayName = "<font color=\"#FFFF00\">君</font>刘禅",
      skills = {
        { id = "ziqiao__skill_em_shu013_1", name = "延熙", text = "君主技，你拥有“续统辅臣诏”。" },
        { id = "ziqiao__skill_em_shu013_2", name = "平明", text = "轮次技，准备阶段，你可以令一名有珠联璧合标记的角色摸一张牌，令其获得“放权”直到你下回合开始。" },
        { id = "ziqiao__skill_em_shu013_3", name = "义兴", text = "结束阶段，你可以选择一项：1.将场上的【锦绣征袍】移动给你；2.将一张防具牌置入一名角色的装备区，然后令其补充珠联璧合标记。" },
      },
    },
    {
      id = "ziqiao_heg__em_wei014", name = "曹丕", title = "挣罗的负屭",
      kingdom = "wei", hp = 4, gender = "male", guests = {},
      displayName = "<font color=\"#FFFF00\">君</font>曹丕",
      skills = {
        { id = "ziqiao__skill_em_wei014_1", name = "黄初", text = "君主技，你拥有“九品中正诰”。" },
        { id = "ziqiao__skill_em_wei014_2", name = "沉吟", text = "出牌阶段限一次，你可以令一名魏势力角色弃置两张牌，若弃牌的角色：为你，你获得“放逐”直到下回合开始；不为你，你摸两张牌，然后若此阶段置入弃牌堆的牌包含四种花色，其回复1点体力。" },
        { id = "ziqiao__skill_em_wei014_3", name = "换斗", text = "准备阶段，若【州郡领兵印】在场上或弃牌堆，你可以移动场上的一张宝物牌。" },
      },
    },
    {
      id = "ziqiao_heg__em_jin040", name = "司马衷", title = "大谬方始",
      kingdom = "jin", hp = 4, gender = "male", guests = {},
      displayName = "<font color=\"#FFFF00\">君</font>司马衷",
      skills = {
        { id = "ziqiao__skill_em_jin040_1", name = "永宁", text = "君主技，你拥有“权欲之厉阶”。" },
        { id = "ziqiao__skill_em_jin040_2", name = "失鹿", text = "当一名角色的【驺虞幡】置入弃牌堆后，除其外的晋势力角色和野心家均可以弃置任意张牌，弃置牌唯一最多的角色获得【驺虞幡】和其余弃置牌。" },
        { id = "ziqiao__skill_em_jin040_3", name = "历劫", text = "锁定技，其他晋势力角色回合内，其每对你连续使用两张牌后，或每摸五张牌后，其选择一项：1.与你交换主将；2.叠置或平置，然后摸两张牌。" },
      },
    },
    {
      id = "ziqiao_heg__han064", name = "董贵人", title = "根株牵连",
      kingdom = "han", hp = 3, gender = "female", guests = {},
      companions = { "ziqiao_heg__han001" },
      skills = {
        { id = "ziqiao__skill_han064_1", name = "近宠", text = "与你相邻或势力相同的其他角色的拼点牌亮出前，你可以观看之且可以用一张手牌替换之，若其赢，你摸一张牌。" },
        { id = "ziqiao__skill_han064_2", name = "伤怜", text = "当你成为伤害牌的目标后，你可以令一名已受伤角色与使用者拼点：若其赢，其弃置使用者的一张牌。" },
      },
    },
    {
      id = "ziqiao_heg__jin040", name = "司马衷", title = "此座可惜",
      kingdom = "jin", hp = 3, gender = "male", guests = {},
      companions = { "ziqiao_heg__jin024" },
      skills = {
        { id = "ziqiao__skill_jin040_1", name = "纯质", text = "锁定技，若你于本回合未使用过【桃】且已受伤，你的伤害牌只能当【桃】使用。" },
        { id = "ziqiao__skill_jin040_2", name = "凌夺", text = "与你势力相同的其他角色出牌阶段，若其于此阶段已造成过伤害，其可以用一个武将交换此武将，然后其可以将一张伤害牌当任意一种伤害牌使用。" },
      },
    },
    {
      id = "ziqiao_heg__qun233", name = "袁谭&袁尚&袁熙", title = "豆萁相煎、同室操戈",
      kingdom = "qun", hp = 4, gender = "male", guests = {},
      guestCompanions = { "ziqiao_heg__wei007" },
      skills = {
        { id = "ziqiao__skill_qun233_1", name = "内伐", text = "出牌阶段开始时，你可以摸一张牌，然后弃置一张牌，你根据此牌类别于本回合获得效果：\n基本牌，只能使用基本牌，使用基本牌的目标上限、次数上限和攻击范围各+1；\n非基本牌，只能使用非基本牌，使用前两张锦囊牌目标上限为2、前两张装备牌时摸两张牌。" },
      },
    },
    {
      id = "ziqiao_heg__shu030", name = "刘封", title = "跋踬螟蛉",
      kingdom = "shu", hp = 4, gender = "male", guests = {},
      skills = {
        { id = "ziqiao__skill_shu030_1", name = "陷嗣", text = "准备阶段，你可以将至多两名角色各一张牌置于武将牌上，称为“逆”；其他角色需要对你使用【杀】时，其可以将两张同颜色的“逆”当【杀】对你使用。" },
      },
    },
    {
      id = "ziqiao_heg__wei037", name = "曹叡", title = "天姿的明君",
      kingdom = "wei", hp = 3, gender = "male", guests = {},
      skills = {
        { id = "ziqiao__skill_wei037_1", name = "兴宫", text = "出牌阶段限一次，你可以重置，或令与你势力相同的角色均可以横置并与你各摸一张牌。" },
        { id = "ziqiao__skill_wei037_2", name = "恢廓", text = "每回合结束时，若本回合与你势力相同的角色共计受到过至少2点伤害，你可以令一名角色判定，若为：黑色，其摸X张牌（X为其已损失的体力值）；红色，其回复1点体力。" },
      },
    },
    {
      id = "ziqiao_heg__wu045", name = "孙皓", title = "江南空座、堕日灼江",
      kingdom = "wu", hp = 4, gender = "male", guests = {},
      skills = {
        { id = "ziqiao__skill_wu045_1", name = "残蚀", text = "每轮各限一次，你摸牌时，你可以改为获得一名其他角色区域内两张牌；没有手牌的其他角色摸牌时，其可以改为获得你区域内两张牌。" },
        { id = "ziqiao__skill_wu045_2", name = "仇海", text = "锁定技，杀死你的奖励牌+1；你杀死其他角色的奖励牌+1。" },
      },
    },
  },
  versions = {
    { normal = "ziqiao_heg__wei002", lord = "ziqiao_heg__em_am_wei002_jin009", lordSkill = "ziqiao__skill_em_am_wei002_jin009_1", wildLord = true },
    { normal = "ziqiao_heg__jin009", lord = "ziqiao_heg__em_am_wei002_jin009", lordSkill = "ziqiao__skill_em_am_wei002_jin009_1", wildLord = true },
    { normal = "ziqiao_heg__han003", lord = "ziqiao_heg__em_han003", lordSkill = "ziqiao__skill_em_han003_1" },
    { normal = "ziqiao_heg__qun004", lord = "ziqiao_heg__em_qun004", lordSkill = "ziqiao__skill_em_qun004_1" },
    { normal = "ziqiao_heg__wu010", lord = "ziqiao_heg__em_wu010", lordSkill = "ziqiao__skill_em_wu010_1" },
    { normal = "ziqiao_heg__shu013", lord = "ziqiao_heg__em_shu013", lordSkill = "ziqiao__skill_em_shu013_1" },
    { normal = "ziqiao_heg__wei014", lord = "ziqiao_heg__em_wei014", lordSkill = "ziqiao__skill_em_wei014_1" },
    { normal = "ziqiao_heg__jin040", lord = "ziqiao_heg__em_jin040", lordSkill = "ziqiao__skill_em_jin040_1" },
  },
}
