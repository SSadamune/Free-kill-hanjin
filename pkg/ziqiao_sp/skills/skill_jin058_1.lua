local Change = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_change"
local SlashTiming = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.slash_use_timing"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_jin058_1" }

local function currentSlashRemaining(room)
  if room == nil or room.current == nil or room.current.dead then return 0 end
  local cur = room.current
  local scope = (cur.phase == Player.Play) and Player.HistoryPhase or Player.HistoryTurn
  return SlashTiming.remainingUses(cur, scope)
end

local function canXiace(player)
  local room = Fk:currentRoom()
  if not SP.present(player) or currentSlashRemaining(room) <= 0 then
    return false
  end
  return #player:getCardIds("he") > 0
end

skill:addEffect("viewas", {
  anim_type = "control",
  pattern = "nullification",
  prompt = "#ziqiao__skill_jin058_1",
  include_equip = true,
  card_filter = function(self, player, to_select, selected)
    return #selected == 0 and table.contains(player:getCardIds("he"), to_select)
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 then return end
    local card = Fk:cloneCard("ziqiao__nullification")
    card:addSubcard(cards[1])
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, player, use)
    local room = player.room
    if currentSlashRemaining(room) <= 0 then return skill.name end
    room:addPlayerMark(room.current, SP.XIACE_MINUS_MARK, 1)
    use.extra_data = use.extra_data or {}
    use.extra_data.ziqiao_xiace_source = Change.skillChangeSourceKey(room, player, skill.name)
  end,
  after_use = function(self, player, use)
    local room = player.room
    if not SP.present(player) then return end
    local sourceKey = use.extra_data and use.extra_data.ziqiao_xiace_source
      or Change.skillChangeSourceKey(room, player, skill.name)
    if room:getTag(sourceKey) then return end
    if #Change.candidates(room, player, true) == 0 then return end
    if room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin058_1-change",
    }) then
      Change.performSkillChangeDeputy(room, player, player, skill.name, nil, sourceKey)
    end
  end,
  enabled_at_play = Util.FalseFunc,
  enabled_at_response = function(self, player, response)
    return not response and canXiace(player)
  end,
  enabled_at_nullification = function(self, player, data)
    return canXiace(player)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin058_1"] = "黠策：将一张牌当【无懈可击】使用并令当前回合角色本回合出【杀】次数-1",
  ["#ziqiao__skill_jin058_1-change"] = "黠策：是否变更你的副将？",
}

return skill
