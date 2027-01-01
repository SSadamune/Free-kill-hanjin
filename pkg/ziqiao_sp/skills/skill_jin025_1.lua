-- JIN025 石崇 · 亿亿
-- 出牌阶段限一次，你可以摸牌至X张（X为全场最大的手牌数+1，至多摸五张），然后将手牌弃置至全场最少。
-- 若如此做，你指定一名手牌数小于等于以此法弃牌数的角色，用所有弃置牌交换其手牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin025_1",
}
skill.ziqiaoImplemented = true

local function previewCounts(room, player)
  local players = room and room:getPresentPlayers() or {}
  local cur = player:getHandcardNum()
  local maxHand = cur
  for _, p in ipairs(players) do
    maxHand = math.max(maxHand, p:getHandcardNum())
  end
  local drawCount = math.min(5, math.max(0, (maxHand + 1) - cur))
  local afterDraw = cur + drawCount
  local minAfter = afterDraw
  for _, p in ipairs(players) do
    if p ~= player then
      minAfter = math.min(minAfter, p:getHandcardNum())
    end
  end
  return afterDraw, minAfter, drawCount
end

skill:addEffect("active", {
  anim_type = "drawcard",
  prompt = function(self, player)
    local afterDraw, minAfter = previewCounts(Fk:currentRoom(), player)
    return "#ziqiao__skill_jin025_1-prompt:::" .. afterDraw .. ":" .. minAfter
  end,
  max_phase_use_time = 1,
  card_num = 0,
  target_num = 0,
  card_filter = Util.FalseFunc,
  target_filter = Util.FalseFunc,
  can_use = function(self, player)
    return player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    if not SP.present(player) then return end
    local _, _, drawCount = previewCounts(room, player)
    if drawCount > 0 then
      player:drawCards(drawCount, skill.name)
    end
    if not SP.present(player) then return end

    -- 弃牌按此刻全场在场角色的实际最少手牌数结算。
    local minHand = player:getHandcardNum()
    for _, p in ipairs(room:getPresentPlayers()) do
      minHand = math.min(minHand, p:getHandcardNum())
    end
    local discardNeed = player:getHandcardNum() - minHand
    if discardNeed <= 0 then return end
    local discarded = Discard.askAndDiscard(player, {
      min_num = discardNeed,
      max_num = discardNeed,
      include_equip = false,
      discard_mode = "effect",
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_jin025_1-discard:::" .. discardNeed .. ":" .. minHand,
    })
    if not discarded or #discarded == 0 or not SP.present(player) then return end

    local count = #discarded
    local candidates = table.filter(room:getPresentPlayers(), function(p)
      return p:getHandcardNum() <= count
    end)
    if #candidates == 0 then return end
    local chosen = room:askToChoosePlayers(player, {
      targets = candidates,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_jin025_1-swap:::" .. count,
    })
    local to = chosen and chosen[1]
    if not to or not SP.present(to) then return end

    local toGain = table.filter(discarded, function(id)
      return room:getCardArea(id) == Card.DiscardPile
    end)
    local oldHand = table.simpleClone(to:getCardIds("h"))
    local moves = {}
    if #oldHand > 0 then
      table.insert(moves, {
        ids = oldHand,
        from = to,
        toArea = Card.DiscardPile,
        moveReason = fk.ReasonJustMove,
        skillName = skill.name,
        proposer = player,
        moveVisible = true,
      })
    end
    if #toGain > 0 then
      table.insert(moves, {
        ids = toGain,
        to = to,
        toArea = Card.PlayerHand,
        moveReason = fk.ReasonJustMove,
        skillName = skill.name,
        proposer = player,
        moveVisible = true,
      })
    end
    if #moves > 0 then
      room:moveCards(table.unpack(moves))
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin025_1-prompt"] = "亿亿：预计摸至 %arg 张，随后弃至 %arg2 张",
  ["#ziqiao__skill_jin025_1-discard"] = "亿亿：弃置 %arg 张手牌（弃至全场最少 %arg2 张）",
  ["#ziqiao__skill_jin025_1-swap"] = "亿亿：选择一名手牌数不大于 %arg 的角色，用本次弃置牌交换其手牌",
}

return skill
