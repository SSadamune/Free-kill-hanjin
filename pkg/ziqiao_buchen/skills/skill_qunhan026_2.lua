local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.middle.common"
local H = require "packages.hegemony.util"
local CardSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local skill = fk.CreateSkill { name = "ziqiao__skill_qunhan026_2" }
skill.ziqiaoImplemented = true

local function options(p, moves, skillName)
  local result = {}
  local shown = p:hasShownSkill(skillName)
  if not shown then
    local deputy = CardSkills.revealPosition(p, skillName)
    if deputy == nil or p:prohibitReveal(deputy) then return result end
  end
  for _, move in ipairs(moves) do
    local to = move.to
    if move.toArea == Card.PlayerHand and to and (shown or to == p) and H.inFormationRelation(p, to) then
      for _, info in ipairs(move.moveInfo) do
        local id = info.cardId
        local card = Fk:getCardById(id)
        local name = card and card.trueName
        if
          name ~= nil
          and (name == "slash" or name == "jink")
          and p:getMark(skill.name .. name .. "-turn") == 0
          and table.contains(to:getCardIds("h"), id)
        then
          result[to] = result[to] or {}
          table.insertIfNeed(result[to], id)
        end
      end
    end
  end
  return result
end
skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, p, moves)
    return p:hasSkill(self) and next(options(p, moves, self:getSkeleton().name)) ~= nil
  end,
  on_cost = function(self, event, target, p, moves)
    local choices = options(p, moves, self:getSkeleton().name)
    for _, holder in ipairs(p.room:getAlivePlayers()) do
      local ids = choices[holder]
      if ids then
        local tos = H.getFormationRelation(holder)
        local players, cards, ok = p.room:askToChooseCardsAndPlayers(
          holder,
          {
            targets = tos,
            min_num = 1,
            max_num = 1,
            min_card_num = 1,
            max_card_num = 1,
            pattern = tostring(Exppattern { id = ids }),
            skill_name = skill.name,
            cancelable = true,
            prompt = "#ziqiao_yanhang-give",
          }
        )
        -- 服务端复核回包：牌必须仍是本次提供的实体牌、仍在持有者手牌中，
        -- 目标也必须来自同一队列；避免虚拟牌 id 或已离开手牌的牌进入结算。
        if ok and type(cards) == "table" and #cards == 1
          and table.contains(ids, cards[1])
          and table.contains(holder:getCardIds("h"), cards[1])
          and type(players) == "table" and #players == 1
          and table.contains(tos, players[1]) then
          event:setCostData(self, { ziqiaoInvoker = holder.id, holder = holder, tos = players, cards = cards })
          return true
        end
      end
    end
  end,
  trigger_times = function(self, event, target, p, moves)
    return 2
  end,
  on_use = function(self, event, target, p)
    local cost = event:getCostData(self)
    if type(cost) ~= "table" or type(cost.cards) ~= "table" then return end
    local id, holder, to = cost.cards[1], cost.holder, cost.tos and cost.tos[1]
    if id == nil or holder == nil then return end
    -- 发动请求期间牌可能已被移出或删除；取不到实体时不再拼技能标记。
    local card = Fk:getCardById(id)
    if card == nil then return end
    p.room:setPlayerMark(p, skill.name .. card.trueName .. "-turn", 1)
    if not M.present(holder) then return end
    holder:showCards({ id })
    if table.contains(holder:getCardIds("h"), id) and M.present(to) then
      p.room:moveCardTo(id, Card.PlayerHand, to, fk.ReasonGive, skill.name, nil, true, holder)
      if M.present(holder) then
        holder:drawCards(1, skill.name)
      end
    end
  end,
})

return skill
