-- WEI094 王凌 · 秘备
-- 锁定技，准备阶段，你令一名除你以外手牌最多的其他角色对你发起“军令”：
-- 若你执行，你摸牌至与其相同（至多摸至五张）；
-- 若你不执行，你展示一张手牌，本回合你使用此牌时弃置一张手牌，然后令此牌多结算一次。
local Junling = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.junling"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei094_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local function maxHandOthers(room, player)
  local maxH, list = -1, {}
  for _, other in ipairs(room:getPresentPlayers()) do
    if other ~= player then
      local h = other:getHandcardNum()
      if h > maxH then
        maxH = h
        list = { other }
      elseif h == maxH then
        table.insert(list, other)
      end
    end
  end
  return list
end

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and data ~= nil and data.phase == Player.Start
      and player:hasSkill(skill.name) and SP.present(player)
      and #maxHandOthers(player.room, player) > 0
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local candidates = maxHandOthers(room, player)
    if #candidates == 0 then return end
    local commander = candidates[1]
    if #candidates > 1 then
      local chosen = room:askToChoosePlayers(player, {
        targets = candidates,
        min_num = 1,
        max_num = 1,
        skill_name = skill.name,
        cancelable = false,
        prompt = "#ziqiao__skill_wei094_1-commander",
      })
      if chosen and chosen[1] then commander = chosen[1] end
    end
    local executed = Junling.ask(commander, player, skill.name)
    if not SP.present(player) then return end
    if executed then
      if SP.present(commander) then
        local cap = math.min(5, commander:getHandcardNum())
        local need = cap - player:getHandcardNum()
        if need > 0 then
          player:drawCards(need, skill.name)
        end
      end
    else
      if not player:isKongcheng() then
        local cards = room:askToCards(player, {
          min_num = 1,
          max_num = 1,
          include_equip = false,
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_wei094_1-show",
        })
        local cid = cards and cards[1]
        if cid and table.contains(player:getCardIds("h"), cid) then
          player:showCards({ cid })
          local card = Fk:getCardById(cid, true)
          if card then
            room:setCardMark(card, SP.MIBEI_CARD_MARK, 1)
          end
          room:addTableMarkIfNeed(player, SP.MIBEI_IDS_MARK, cid)
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  [SP.MIBEI_CARD_MARK] = "秘备",
  ["#ziqiao__skill_wei094_1-commander"] = "秘备：选择一名手牌最多的其他角色对你发起军令",
  ["#ziqiao__skill_wei094_1-show"] = "秘备：展示一张手牌，本回合使用该牌时弃置一张手牌并令其多结算一次",
  ["#ziqiao__skill_wei094_1-discard"] = "秘备：弃置一张手牌，令此牌多结算一次",
}

return skill
