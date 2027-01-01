-- HAN050 傅燮 · 灼峙
-- 出牌阶段限X次（X为势力数），你可以选择一名手牌数等于你的其他角色，
-- 弃置一张牌并对其造成1点伤害，伤害结算后，其选择一项：1.摸一张牌；2.结束此阶段和本回合。
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han050_1",
  max_phase_use_time = function(self, player)
    return SP.factionCount(player)
  end,
}
skill.ziqiaoImplemented = true

local function discardableCards(player)
  return SharedDiscard.discardableCards(player, {
    include_equip = true,
    skill_name = skill.name,
  })
end

skill:addEffect("active", {
  anim_type = "offensive",
  prompt = "#ziqiao__skill_han050_1-prompt",
  card_num = 1,
  target_num = 1,
  include_equip = true,
  expand_pile = SharedDiscard.discardSkillPile,
  can_use = function(self, player)
    local room = Fk:currentRoom()
    if not room or #discardableCards(player) == 0 then return false end
    if player:usedSkillTimes(skill.name, Player.HistoryPhase) >= SP.factionCount(player) then
      return false
    end
    local ownHand = player:getHandcardNum()
    return table.find(room:getPresentPlayers(), function(p)
      return p ~= player and p:getHandcardNum() == ownHand
    end) ~= nil
  end,
  card_filter = function(self, player, to_select, selected)
    return #selected == 0 and table.contains(discardableCards(player), to_select)
  end,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and to_select ~= player
      and to_select:getHandcardNum() == player:getHandcardNum()
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    local cards = effect.cards or {}
    if not SP.present(player) or not SP.present(target) or #cards ~= 1 then return end
    room:throwCard(cards, skill.name, player, player)
    if not SP.present(target) then return end
    room:damage {
      from = player,
      to = target,
      damage = 1,
      skillName = skill.name,
    }
    if not SP.present(target) then return end
    local choice = room:askToChoice(target, {
      choices = { "ziqiao__skill_han050_1_draw", "ziqiao__skill_han050_1_end" },
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_han050_1-choice:" .. player.id,
    })
    if choice == "ziqiao__skill_han050_1_draw" then
      target:drawCards(1, skill.name)
    elseif choice == "ziqiao__skill_han050_1_end" then
      -- 结束此阶段和本回合：仍按引擎退出顺序触发出牌阶段结束时与回合结束时，跳过中间剩余阶段。
      player:endPlayPhase()
      local turnEvt = room.logic:getCurrentEvent():findParent(GameEvent.Turn, true)
      if turnEvt and turnEvt.data then
        turnEvt.data.turn_end = true
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han050_1-prompt"] = "灼峙：弃置一张牌并选择一名手牌数等于你的其他角色，对其造成1点伤害",
  ["#ziqiao__skill_han050_1-choice"] = "灼峙：选择摸一张牌，或结束 %src 的出牌阶段和本回合",
  ["ziqiao__skill_han050_1_draw"] = "摸一张牌",
  ["ziqiao__skill_han050_1_end"] = "结束此阶段和本回合",
}

return skill
