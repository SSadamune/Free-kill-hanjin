local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"

local skill = fk.CreateSkill { name = "ziqiao__skill_shuxxx_1", derived_piles = SP.LANQIE_PILE }
skill.ziqiao_exchange_marks = { SP.LANQIE_INVALID }
Markers.register(skill.name, SP.LANQIE_PILE)

local function collectDiscardedBy(room, player, data)
  local ids = {}
  for _, move in ipairs(data) do
    if move.from ~= nil and move.proposer == player
      and move.moveReason == fk.ReasonDiscard
      and move.toArea == Card.DiscardPile then
      for _, info in ipairs(move.moveInfo or {}) do
        if info.cardId and room:getCardArea(info.cardId) == Card.DiscardPile then
          table.insertIfNeed(ids, info.cardId)
        end
      end
    end
  end
  return ids
end

local function lanqieLegalTargets(room, player, pile)
  if #pile == 0 then return {}, nil end
  local slash = Fk:cloneCard("ziqiao__slash")
  slash:addSubcards(pile)
  slash.skillName = skill.name
  if player:prohibitUse(slash) then return {}, slash end
  local legal = {}
  for _, other in ipairs(room:getOtherPlayers(player)) do
    if SP.present(other) and player:canUseTo(slash, other, { bypass_times = true }) then
      table.insert(legal, other)
    end
  end
  return legal, slash
end

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or not player:hasSkill(skill.name) then return false end
    return #collectDiscardedBy(player.room, player, data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local ids = collectDiscardedBy(player.room, player, data)
    if #ids == 0 then return false end
    if player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shuxxx_1-pile:::" .. #ids,
    }) then
      event:setCostData(self, { cards = ids })
      return true
    end
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cards = (event:getCostData(self) or {}).cards or {}
    local still = table.filter(cards, function(id)
      return room:getCardArea(id) == Card.DiscardPile
    end)
    if #still > 0 and SP.present(player) then
      local source = Markers.chooseForSkill(player, self, skill.name)
      if source then Markers.put(player, source, skill.name, still, true) end
    end
  end,
})

skill:addEffect(fk.TurnEnd, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or not player:hasSkill(skill.name) then return false end
    local pile = player:getPile(SP.LANQIE_PILE)
    if #pile == 0 then return false end
    local legal = lanqieLegalTargets(player.room, player, pile)
    return #legal > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local pile = table.simpleClone(player:getPile(SP.LANQIE_PILE))
    local legal, slash = lanqieLegalTargets(room, player, pile)
    if #legal == 0 or slash == nil then return end
    local maxTargets = math.min(#pile, #legal)
    local tos = room:askToChoosePlayers(player, {
      targets = legal,
      min_num = 1,
      max_num = maxTargets,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shuxxx_1-slash:::" .. maxTargets,
      cancelable = false,
    })
    if not tos or #tos == 0 then
      tos = { legal[1] }
    end
    local use = {
      from = player,
      tos = tos,
      card = slash,
      extraUse = true,
      extra_data = { bypass_times = true },
    }
    room:useCard(use)

    local allHit = #(use.tos or {}) > 0
    for _, to in ipairs(use.tos or {}) do
      if not (use.damageDealt and (use.damageDealt[to] or 0) > 0) then
        allHit = false
        break
      end
    end
    if not allHit then return end

    room:setPlayerMark(player, SP.LANQIE_INVALID, 1)
    if not SP.present(player) then return end
    local giveable = table.filter(pile, function(id)
      return room:getCardArea(id) == Card.DiscardPile
    end)
    local others = table.filter(room:getOtherPlayers(player), SP.present)
    if #giveable > 0 and #others > 0 then
      room:askToYiji(player, {
        cards = giveable,
        targets = others,
        skill_name = skill.name,
        min_num = 0,
        max_num = #giveable,
        prompt = "#ziqiao__skill_shuxxx_1-give",
        expand_pile = giveable,
      })
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao_sp_lanqie"] = "岚切",
  ["#ziqiao__skill_shuxxx_1-pile"] = "岚切：是否将这 %arg 张弃置的牌置于武将牌上？",
  ["#ziqiao__skill_shuxxx_1-slash"] = "岚切：选择至多 %arg 名角色作为此【杀】的目标",
  ["#ziqiao__skill_shuxxx_1-give"] = "岚切：你可以将转化所用的牌交给任意名其他角色",
}

return skill
