local Heg = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"

local M = {}

function M.effectable(player, name)
  local skill = Fk.skills[name]
  return skill and player:hasSkill(name) and skill:isEffectable(player)
end

M.incomeAffinity = {
  ziqiao__skill_shu003_1 = 1, -- 咆哮
  ziqiao__skill_qun004_1 = 1, -- 乱击
  ziqiao__crossbow_skill = 1,
  ["#crossbow_skill"] = 1,
  ziqiao__skill_wu001_1 = 0.65, -- 制衡
  ziqiao__luminous_pearl_skill = 0.65,
  ziqiao__skill_wu008_2 = 0.65, -- 枭姬
  ziqiao__skill_shu007_1 = 1, -- 集智
  ziqiao__skill_han014_1 = 1, -- 摧破
  ziqiao__skill_shu008_1 = 0.65, -- 烈勇
}

-- Public reactions that can compensate the recipient for losing HP to damage.
M.recoveryReactions = {
  ziqiao__skill_wei001_1 = { value = 1, draws = true }, -- 奸雄
  ziqiao__skill_wei002_1 = { value = 1 }, -- 狼顾
  ziqiao__skill_wei003_1 = { value = 1 }, -- 刚烈
  ziqiao__skill_wei006_2 = { value = 2, draws = true }, -- 遗计
  ziqiao__skill_wei013_2 = { value = 2, draws = true }, -- 节命
  ziqiao__skill_wei014_2 = { value = 1 }, -- 放逐
  ziqiao__skill_wei017_2 = { value = 1, draws = true }, -- 忘隙
  ziqiao__skill_wei020_2 = { value = 1.5, draws = true }, -- 智愚
  ziqiao__skill_wei023_1 = { value = 1 }, -- 横江
  ziqiao__skill_wei044_1 = { value = 1.5 }, -- 胆戾
  ziqiao__skill_qun009_1 = { value = 1.5 }, -- 化形
  ziqiao__skill_qun023_2 = { value = 1, needsHand = true }, -- 附敌
  ziqiao__skill_han022_2 = { value = 1.5, oncePerTurn = true }, -- 安境
  ziqiao__skill_shu024_2 = { value = 1 }, -- 恩怨
}

-- Use only public state. A limited effect stops contributing after it is spent.
M.dyingProtection = {
  ziqiao__skill_shu010_2 = function(player) -- 涅槃
    return player:usedSkillTimes("ziqiao__skill_shu010_2", Player.HistoryGame) == 0 and 2.5 or 0
  end,
  ziqiao__skill_em_shu001_3 = function(player) -- 激诏
    return player:getMark("ziqiao__skill_em_shu001_3-used") == 0 and 2.5 or 0
  end,
  ziqiao__skill_han023_2 = function(player) -- 心疾
    return player.maxHp > 1 and 2 or 0
  end,
  ziqiao__skill_wu013_1 = function(player, ai) -- 不屈
    local suits = {}
    for _, id in ipairs(player:getPile("创")) do
      local suit = Fk:getCardById(id).suit
      if suit ~= Card.NoSuit then table.insertIfNeed(suits, suit) end
    end
    return Personality.expectedValue(ai, 2.5 * (4 - #suits) / 4)
  end,
}

local playStages = {
  ziqiao__array_summon = "support", -- 阵法召唤
  ziqiao__skill_han007_1 = "draw", -- 敏思
  ziqiao__skill_wu001_1 = "draw", -- 制衡
  ziqiao__luminous_pearl_skill = "draw",
  ziqiao__sihai_liuqian_skill = "disrupt",
  ziqiao__wooden_ox_skill = "last",
  ziqiao__skill_qun001_2 = "disrupt", -- 除疠
  ziqiao__skill_wu006_1 = { disrupt = true, delayed = true }, -- 国色
  ziqiao__skill_wu004_1 = "draw", -- 苦肉与诈降
  ziqiao__skill_qun013_2 = "draw", -- 雄异
  ziqiao__retinue_skill_lujiang_shangjia = { draw = true, attack_prep = true },
  ziqiao__retinue_skill_bingzhou_langqi = "attack_prep",
  ziqiao__retinue_skill_wenhu = "last",
  ziqiao__skill_wu008_1 = "support", -- 结姻
  ziqiao__skill_wu015a_1 = "support", -- 直谏
  ziqiao__skill_jin013_2 = "disrupt", -- 克清
  ziqiao__skill_qun018_1 = "disrupt", -- 祸水
  ziqiao__skill_wu012_1 = "attack_prep", -- 天义
  ziqiao__skill_wei012_1 = "damage", -- 强袭
  ziqiao__skill_wei013_1 = "damage", -- 驱虎
  ziqiao__skill_han013_1 = "attack_prep", -- 奋钺
  ziqiao__skill_qun007_2 = "damage", -- 乱武
  ziqiao__retinue_skill_qingzhou_jingrui = "damage",
  ziqiao__skill_shu001_1 = "support", -- 仁德
  ziqiao__skill_shu012_1 = "disrupt", -- 挑衅
  ziqiao__skill_qun003_1 = "damage", -- 离间
  ziqiao__skill_jin006_1 = "draw", -- 三陈
  ziqiao__skill_jin016_2 = "last", -- 风物
  ziqiao__skill_shu010_1_recast = "recast",
  ziqiao__skill_jin011_1 = "disrupt", -- 果毅
  ziqiao__skill_em_qun010_3 = "setup", -- 问道
  ziqiao__skill_qun021_1 = "disrupt", -- 庸肆
  ziqiao__skill_shu022_1 = "damage",
  ziqiao__skill_jin018_2 = "disrupt",
  ziqiao__retinue_skill_feixiongjun = "damage",
  ziqiao__skill_wei020_1 = "draw",
  ziqiao__skill_wei021b_1 = "disrupt",
  ziqiao__skill_wei021b_2 = "last",
  ziqiao__skill_shu023_1 = "draw",
  ziqiao__skill_wei037_1 = "support",
  ziqiao__skill_wu007_2 = "draw",
  ziqiao__skill_qun022a_1 = "draw",
  ziqiao__skill_jin020_2 = "last",
  ziqiao__skill_wu021_2 = "disrupt",
  ziqiao__skill_wu024_2 = "disrupt",
  ziqiao__skill_em_wei001_2 = "draw",
  ziqiao__skill_wei035_1 = "disrupt",
  ziqiao__skill_han051_1 = "disrupt",
  ziqiao__skill_qun033_2 = "support",
  ziqiao__skill_shu091_1 = "last",
  ["ziqiao__chuming_other&"] = "disrupt",
  ["ziqiao__lingduo_other&"] = "damage",
  ziqiao__skill_em_han001_banner = "last",
  ziqiao__skill_qun139_2 = "last",
  ziqiao__skill_wu028_1 = "attack_prep",
  ziqiao__skill_wu028_2 = "draw",
  ziqiao__skill_wu048_1 = "disrupt",
  ziqiao__retinue_skill_jiefanwei = "support",
  ziqiao__skill_em_jin001_consume = { draw = true, last = true },
  ziqiao__skill_han027_1 = "damage",
  ziqiao__skill_han027_1_zongheng = "damage",
  ziqiao__skill_wei058_1 = "disrupt",
  ziqiao__skill_wei058_1_zongheng = "disrupt",
  ziqiao__skill_shu074_2 = "disrupt",
  ziqiao__skill_shu074_2_zongheng = "disrupt",
  ziqiao__skill_wu089_2 = "attack_prep",
  ziqiao__skill_wu089_2_zongheng = "attack_prep",
  ziqiao__skill_qun078_1 = "disrupt",
  ziqiao__skill_qun078_1_zongheng = "disrupt",
  ziqiao__skill_jin042_1 = "damage",
  ziqiao__skill_jin042_1_zongheng = "damage",
  ziqiao__skill_jin045_1 = "attack_prep",
  ziqiao__mojun_xijieling = "damage",
}

function M.playsAt(name, stage)
  local assigned = playStages[name]
  return assigned == stage or (type(assigned) == "table" and assigned[stage])
end

local longdan, wuku, xiewei = "ziqiao__skill_shu005_1", "ziqiao__skill_jin006_3", "ziqiao__skill_qun139_1"
M.viewAs = {
  slash = { "ziqiao__skill_weijin069_1", "ziqiao__skill_shu002_1", longdan, wuku, xiewei, "ziqiao__skill_shu054_1", "ziqiao_battle_royal&" },
  dismantlement = { "ziqiao__skill_wu002_1" }, -- 奇袭
  supply_shortage = { "ziqiao__skill_wei010_1" },
  jink = { "ziqiao__skill_weijin069_1", "ziqiao__skill_wei007_1", longdan, wuku, xiewei, "ziqiao__skill_jinwu055_2", "ziqiao_battle_royal&" },
  peach = { longdan, "ziqiao__skill_qun001_1", wuku },
  nullification = { "ziqiao__skill_shu011_3", "ziqiao__retinue_skill_bazhenbing_viewas", wuku,
    "ziqiao__skill_jinwu055_2" },
  iron_chain = { "ziqiao__skill_shu010_1", "ziqiao__skill_jin017_3" },
  fire_attack = { "ziqiao__skill_shu011_2" },
  duel = { "ziqiao__qun_cards_state", wuku },
  unexpectation = { "ziqiao__skill_jin006_2", wuku },
}

M.pindian = {
  "ziqiao__skill_han008_1", "ziqiao__skill_han010_1", "ziqiao__skill_han013_1", "ziqiao__skill_han017_1",
  "ziqiao__skill_han017_2", "ziqiao__skill_jin008_2", "ziqiao__skill_qun015_1", "ziqiao__skill_shu015_2",
  "ziqiao__skill_wei013_1", "ziqiao__skill_wu010_2", "ziqiao__skill_wu012_1", "ziqiao__skill_wu012_2",
}

M.retrial = {
  ziqiao__skill_wei002_2 = "hand_or_equip", -- 鹰视
  ziqiao__skill_qun010_2 = "black_hand_or_equip", -- 鬼道
}

-- These skills change the engine's Slash allowance. The AI queries the native
-- target modifiers to account for their current marks and target restrictions.
M.extraSlash = {
  "ziqiao__skill_shu003_1", "ziqiao__skill_wu012_1", "ziqiao__skill_wu004_2", "#crossbow_skill",
}

M.ignoreSlashArmor = { "#qinggang_sword_skill" }
M.extraJink = {
  ziqiao__skill_qun002_1 = true,
  ziqiao__skill_wu016_1 = true,
  ziqiao__skill_wu017_2 = true,
}

local function hasGeneral(target, deputy)
  local name = Exchange.publicGeneral(target, deputy)
  return name == "anjiang" or (Fk.generals[name] ~= nil and not Exchange.isSoldier(name))
end

-- Evaluate only information available to the attacker before choosing a target.
M.forceSlashHit = {
  ziqiao__skill_qun002_1 = Util.TrueFunc, -- 无双
  ziqiao__skill_wu016_1 = function(source, target) return source:distanceTo(target) == 1 end, -- 短兵
  ziqiao__skill_wu017_2 = function(source, target) -- 鸟翔
    return source:hasShownSkill("ziqiao__skill_wu017_2") and Heg.inSiegeRelation(source, source, target)
  end,
  ziqiao__skill_shu006_2 = function(_, target) -- 铁骑
    return hasGeneral(target, false) or hasGeneral(target, true)
  end,
  ziqiao__skill_shu008_1 = function(source, target) -- 烈勇
    return target:getHandcardNum() <= source:getHandcardNum() or target.hp >= source.hp
  end,
  ziqiao__skill_qun008_2 = function(_, target) -- 猛撼
    return table.find(target:getCardIds("e"), function(id) return not target:prohibitDiscard(id) end) ~= nil
  end,
  ziqiao__skill_shu036_1 = function(_, target) -- 越险
    return not target:isWounded() or target:getHandcardNum() >= 2
  end,
  ziqiao__chixiao_sword_skill = function(source, target)
    return (Heg.isBigKingdomPlayer(source) and Heg.isSmallKingdomPlayer(target))
      or (Heg.isSmallKingdomPlayer(source) and Heg.isBigKingdomPlayer(target))
  end,
}

return M
