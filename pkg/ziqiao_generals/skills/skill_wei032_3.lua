local Materials = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_materials"
-- WEI032 郭淮 · 屏御
-- 副将技：同势力其他角色需要使用【闪】时，可先请求郭淮；郭淮选择是否
-- 实际打出一张【闪】，该牌视为请求者使用。仅响应使用请求。
local H = require "packages.hegemony.util"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei032_3",
  tags = { Skill.DeputyPlace },
}
skill.ziqiaoImplemented = true

local function isJink(pattern)
  return pattern ~= nil and Exppattern:Parse(pattern):matchExp("jink|0|nosuit|none")
end

local function canOffer(target, player)
  return target ~= nil and player ~= nil and target ~= player
    and not target.dead and not player.dead
    and player:hasShownSkill(skill.name)
    and H.compareKingdomWith(target, player)
end

--- 郭淮先实际打出闪，请求者沿用实体材料或国战标记；八卦阵等无实体的闪也可打出。
---@param room Room
---@param target ServerPlayer
---@param player ServerPlayer
---@param prompt string
---@return table?
local function playJinkFor(room, target, player, prompt)
  local response = room:askToResponse(player, {
    pattern = "jink",
    skill_name = skill.name,
    prompt = prompt,
    cancelable = true,
  })
  if response == nil or response.card == nil then return end
  local card = Fk:cloneCard("jink")
  card.skillName = skill.name
  local fromMark = MarkCards.inherit(room, response.card, card)
  local hasMaterials = #Card:getIdList(response.card) > 0

  response.skipDrop = true
  room:responseCard(response)
  if hasMaterials and not fromMark then
    local ids = Materials.current(room, response.card, response)
    if #ids == 0 then
      -- skipDrop 为移交保留了实体。若移交失败，补做打出流程的正常收尾。
      local left = Materials.original(room, response.card, { Card.Processing })
      if #left > 0 then room:moveCardTo(left, Card.DiscardPile, nil, fk.ReasonResponse) end
      return
    end
    card:addSubcards(ids)
  end
  local result = { from = target, card = card, extra_data = {} }
  result.extra_data.ziqiao_pingyu_user = target.id
  result.extra_data.ziqiao_pingyu_responder = player.id
  result.tos = {}
  return result
end

local function askRequest(target, player, prompt)
  local room = target.room
  local choice = room:askToChoice(target, {
    choices = { "request", "cancel" },
    skill_name = skill.name,
    prompt = prompt,
    cancelable = false,
  })
  if choice ~= "request" then return false end
  return room:askToSkillInvoke(player, {
    skill_name = skill.name,
    prompt = "#ziqiao__skill_wei032_3-invoke:" .. target.id,
  })
end

skill:addEffect(fk.AskForCardUse, {
  global = true,
  can_trigger = function(self, event, target, player, data)
    return canOffer(target, player) and isJink(data.pattern)
  end,
  on_cost = function(self, event, target, player, data)
    return askRequest(target, player, "#ziqiao__skill_wei032_3-request_use")
  end,
  on_use = function(self, event, target, player, data)
    data.result = playJinkFor(player.room, target, player,
      "#ziqiao__skill_wei032_3-play")
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_wei032_3"] = "屏御",
  ["#ziqiao__skill_wei032_3-request_use"] = "屏御：是否请求郭淮替你使用【闪】",
  ["#ziqiao__skill_wei032_3-invoke"] = "屏御：是否替其打出【闪】",
  ["#ziqiao__skill_wei032_3-play"] = "屏御：选择一张【闪】",
  ["request"] = "请求",
  ["cancel"] = "取消",
}

return skill
