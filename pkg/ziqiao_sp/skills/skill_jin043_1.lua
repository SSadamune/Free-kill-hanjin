-- JIN043 邓艾 · 屯田
-- 当你于回合外失去牌后，你可以判定，若为红桃，则获得判定牌，否则将之置于武将牌上，
-- 称为“田”；你计算与其他角色的距离-X（X为“田”数）。
local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local Distance = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.distance_corrections"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = Distance.TUNTIAN,
  derived_piles = SP.TIAN_PILE,
}
skill.ziqiaoImplemented = true
Markers.register(skill.name, SP.TIAN_PILE)

local function lostOwnCard(player, data)
  for _, move in ipairs(data or {}) do
    if move.from == player then
      local stayInHE = move.to == player
        and (move.toArea == Card.PlayerHand or move.toArea == Card.PlayerEquip)
      if not stayInHE then
        for _, info in ipairs(move.moveInfo or {}) do
          if info.fromArea == Card.PlayerHand or info.fromArea == Card.PlayerEquip then
            return true
          end
        end
      end
    end
  end
  return false
end

skill:addEffect(fk.AfterCardsMove, {
  anim_type = "special",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and SP.present(player)
      and player.phase == Player.NotActive
      and lostOwnCard(player, data)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_jin043_1-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local judge = {
      who = player,
      reason = skill.name,
      pattern = ".|.|heart",
      skipDrop = true,
    }
    room:judge(judge)
    if not judge.card then return end
    local cid = judge.card:getEffectiveId()
    if room:getCardArea(cid) ~= Card.Processing then return end
    if SP.present(player) then
      if judge.card.suit == Card.Heart then
        room:obtainCard(player, cid, true, fk.ReasonJustMove, player, skill.name)
        return
      else
        local source = Markers.chooseForSkill(player, self, skill.name)
        if source then
          Markers.put(player, source, skill.name, { cid }, true)
          return
        end
      end
    end
    room:moveCardTo(cid, Card.DiscardPile, nil, fk.ReasonJudge)
  end,
})

skill:addEffect("distance", {
  correct_func = function(self, from, to)
    return Distance.correction(from, skill.name)
  end,
})

Fk:loadTranslationTable {
  [SP.TIAN_PILE] = "田",
  ["#ziqiao__skill_jin043_1-invoke"] = "屯田：你可以进行判定，红桃获得之，否则置为“田”",
}

return skill
