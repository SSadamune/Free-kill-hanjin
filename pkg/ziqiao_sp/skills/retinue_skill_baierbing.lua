-- SHU067 陈到关联翼从「白毦兵」
-- 你可以将一张普通锦囊牌当【杀】使用，然后若此【杀】造成伤害，
-- 你可以视为使用转化所用的牌且目标+X（X为白毦兵的数量）。
local CardUseTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Retinues = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__retinue_skill_baierbing",
}
skill.ziqiaoImplemented = true

local EXTRA_MARK = "ziqiao_sp_baierbing_extra"
local RETINUE_GENERAL = "ziqiao_heg__retinue_baierbing"

local function countBaierbing(player)
  if player == nil then return 0 end
  local count = 0
  for _, instance in ipairs(Retinues.instances(player)) do
    if instance.general == RETINUE_GENERAL then
      count = count + 1
    end
  end
  if count == 0 and player:hasSkill(skill.name) then
    count = 1
  end
  return count
end

local function hasCommonTrick(player)
  for _, cid in ipairs(player:getHandlyIds()) do
    local card = Fk:getCardById(cid)
    if card and card:isCommonTrick() then return true end
  end
  return false
end

skill:addEffect("viewas", {
  anim_type = "offensive",
  pattern = "slash",
  prompt = "#ziqiao__retinue_skill_baierbing-prompt",
  handly_pile = true,
  card_filter = function(self, player, to_select, selected)
    if #selected > 0 then return false end
    local card = Fk:getCardById(to_select)
    return card ~= nil and card:isCommonTrick()
  end,
  view_as = function(self, player, cards)
    if #cards ~= 1 then return nil end
    local card = Fk:cloneCard("ziqiao__slash")
    card:addSubcard(cards[1])
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, player, use)
    if use and use.card and #(use.card.subcards or {}) == 1 then
      local orig = Fk:getCardById(use.card.subcards[1], true)
      if orig then
        use.extra_data = use.extra_data or {}
        use.extra_data.ziqiao_baierbing_origin = orig.name
      end
    end
  end,
  enabled_at_play = function(self, player)
    return hasCommonTrick(player)
  end,
  enabled_at_response = function(self, player, response)
    return not response and hasCommonTrick(player)
  end,
})

skill:addEffect("targetmod", {
  extra_target_func = function(self, player, card_skill, card)
    if player == nil or card == nil then return 0 end
    local extra = player:getMark(EXTRA_MARK)
    if extra and extra > 0 and table.contains(card.skillNames, skill.name) then
      return extra
    end
  end,
})

skill:addEffect(fk.CardUseFinished, {
  is_delay_effect = true,
  mute = true,
  can_trigger = function(self, event, target, player, data)
    if target ~= player or not SP.present(player) or data == nil or data.card == nil then
      return false
    end
    if not table.contains(data.card.skillNames or {}, skill.name) then return false end
    if data.card.trueName ~= "slash" then return false end
    local dealt = false
    for _, dmg in pairs(data.damageDealt or {}) do
      if dmg > 0 then
        dealt = true
        break
      end
    end
    if not dealt then return false end
    local origName = data.extra_data and data.extra_data.ziqiao_baierbing_origin
    if type(origName) ~= "string" or Fk.all_card_types[origName] == nil then return false end
    local virt = Fk:cloneCard(origName)
    virt.skillName = skill.name
    return player:canUse(virt, { bypass_times = true })
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local origName = data.extra_data and data.extra_data.ziqiao_baierbing_origin
    if type(origName) ~= "string" or Fk.all_card_types[origName] == nil then return end
    local x = countBaierbing(player)
    room:setPlayerMark(player, EXTRA_MARK, x)
    local ok, err = pcall(function()
      CardUseTargets.askToUseVirtualCard(room, player, {
        name = origName,
        skill_name = skill.name,
        prompt = "#ziqiao__retinue_skill_baierbing-followup:::" .. Fk:translate(origName) .. ":" .. x,
        cancelable = true,
        extra_data = { bypass_times = true },
        policy = CardUseTargets.default { names = { origName } },
      })
    end)
    room:setPlayerMark(player, EXTRA_MARK, 0)
    if not ok then error(err, 0) end
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "白毦兵",
  [":" .. skill.name] = "你可以将一张普通锦囊牌当【杀】使用，然后若此【杀】造成伤害，你可以视为使用转化所用的牌且目标+X（X为白毦兵的数量）。",
  ["#ziqiao__retinue_skill_baierbing-prompt"] = "白毦兵：将一张普通锦囊牌当【杀】使用",
  ["#ziqiao__retinue_skill_baierbing-followup"] = "白毦兵：你可以视为使用一张【%arg】（目标上限+%arg2）",
}

return skill
