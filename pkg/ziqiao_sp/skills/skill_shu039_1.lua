-- SHU039 关银屏 · 血祭
-- 当一名角色使用红色【杀】时，你可以重铸一张牌并令此牌改为火【杀】<残躯→伤害+1>，
-- 若重铸牌为红色，其可以横置至多两名角色。
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu039_1",
}
skill.ziqiaoImplemented = true

skill:addEffect(fk.AfterCardUseDeclared, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name) and SP.present(player) and not player:isNude()
      and data ~= nil and data.card ~= nil
      and data.card.trueName == "slash" and data.card.color == Card.Red
  end,
  on_cost = function(self, event, target, player, data)
    local cards = player.room:askToCards(player, {
      min_num = 1,
      max_num = 1,
      include_equip = true,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_shu039_1-recast:" .. (target and target.id or player.id),
    })
    if cards and #cards == 1 then
      event:setCostData(self, { card = cards[1] })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cid = (event:getCostData(self) or {}).card
    if not cid then return end
    local recastColor = Fk:getCardById(cid).color
    room:recastCard({ cid }, player, skill.name)

    local oldAdapt = data.card.extra_data and data.card.extra_data.ziqiao_adaptation
    data:changeCard("ziqiao__fire__slash", data.card.suit, data.card.number, skill.name)
    if oldAdapt then
      data.card.extra_data = table.simpleClone(data.card.extra_data or {})
      data.card.extra_data.ziqiao_adaptation = table.clone(oldAdapt)
    end
    Adaptation.addEntry(data, {
      id = "ziqiao__skill_shu039_1_canqu_" .. player.id,
      condition = "canqu",
      effect = "damage",
    })

    if recastColor == Card.Red and target and SP.present(target) then
      local unchained = table.filter(room:getPresentPlayers(), function(p)
        return not p.chained
      end)
      if #unchained > 0 then
        local chosen = room:askToChoosePlayers(target, {
          min_num = 1,
          max_num = math.min(2, #unchained),
          targets = unchained,
          skill_name = skill.name,
          cancelable = true,
          prompt = "#ziqiao__skill_shu039_1-chain",
        })
        if chosen and #chosen > 0 then
          room:sortByAction(chosen)
          for _, p in ipairs(chosen) do
            if SP.present(p) and not p.chained then
              p:setChainState(true)
            end
          end
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu039_1-recast"] = "血祭：你可以重铸一张牌，令 %src 使用的红色【杀】改为火【杀】〈残躯→伤害+1〉",
  ["#ziqiao__skill_shu039_1-chain"] = "血祭：你可以横置至多两名角色",
}

return skill
