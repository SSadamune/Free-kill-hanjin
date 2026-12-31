-- WEI070 曹婴 · 凌人
-- 当你使用伤害牌指定目标后，你可以展示一个目标至多两张手牌且可以移去一张“谍”，
-- 若有展示牌与此“谍”：花色相同，此牌对其伤害+1；牌名相同，你获得该牌名的展示牌。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei070_2",
}
skill.ziqiaoImplemented = true

local function targetCandidates(data)
  return table.filter((data and data.use and data.use.tos) or {}, function(p)
    return SP.present(p) and not p:isKongcheng()
  end)
end

skill:addEffect(fk.TargetSpecified, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name) and SP.present(player)
      and data ~= nil and data.firstTarget
      and data.card ~= nil and data.card.is_damage_card
      and #targetCandidates(data) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local candidates = targetCandidates(data)
    if #candidates == 0 then return false end
    local chosen = room:askToChoosePlayers(player, {
      targets = candidates,
      min_num = 1,
      max_num = 1,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_wei070_2-target",
    })
    local to = chosen and chosen[1]
    if not to then return false end
    event:setCostData(self, { tos = { to } })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local to = (event:getCostData(self) or {}).tos and event:getCostData(self).tos[1]
    if not SP.present(player) or not SP.present(to) or to:isKongcheng() then return end
    local maxShow = math.min(2, to:getHandcardNum())
    local picked = room:askToChooseCards(player, {
      target = to,
      min = 1,
      max = maxShow,
      flag = "h",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei070_2-show::" .. to.id .. ":" .. maxShow,
    })
    if not picked or #picked == 0 then return end
    to:showCards(picked, player)

    local shownInfo = {}
    for _, cid in ipairs(picked) do
      local c = Fk:getCardById(cid)
      if c then
        table.insert(shownInfo, { id = cid, suit = c.suit, trueName = c.trueName })
      end
    end

    local die = player:getPile(SP.DIE_PILE)
    if #die == 0 or not SP.present(player) then return end
    local removed = room:askToCards(player, {
      min_num = 1,
      max_num = 1,
      include_equip = false,
      pattern = tostring(Exppattern { id = die }),
      expand_pile = SP.DIE_PILE,
      skill_name = skill.name,
      cancelable = true,
      prompt = "#ziqiao__skill_wei070_2-remove::" .. to.id .. ":" .. table.concat(picked, ":"),
    })
    local dieId = removed and removed[1]
    if not dieId or not table.contains(die, dieId) then return end
    local dieCard = Fk:getCardById(dieId, true)
    room:moveCardTo({ dieId }, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name, nil, true, player)

    local sameSuit = false
    local sameNameIds = {}
    for _, info in ipairs(shownInfo) do
      if dieCard and info.suit ~= Card.NoSuit and info.suit == dieCard.suit then
        sameSuit = true
      end
      if dieCard and info.trueName == dieCard.trueName then
        table.insertIfNeed(sameNameIds, info.id)
      end
    end
    if sameSuit and data.use then
      data.use.extra_data = data.use.extra_data or {}
      local map = data.use.extra_data.ziqiao_sp_lingren_plus or {}
      map[to.id] = (map[to.id] or 0) + 1
      data.use.extra_data.ziqiao_sp_lingren_plus = map
    end
    if #sameNameIds > 0 and SP.present(player) and SP.present(to) then
      local stillInHand = table.filter(sameNameIds, function(cid)
        return table.contains(to:getCardIds("h"), cid)
      end)
      if #stillInHand > 0 then
        room:obtainCard(player, stillInHand, true, fk.ReasonPrey, player, skill.name)
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei070_2-target"] = "凌人：你可以选择一个目标展示其至多两张手牌，并可移去一张“谍”",
  ["#ziqiao__skill_wei070_2-show"] = "凌人：展示 %dest 至多 %arg 张手牌",
  ["#ziqiao__skill_wei070_2-remove"] = "凌人：你可以移去一张“谍”以比对花色与牌名",
}

return skill
