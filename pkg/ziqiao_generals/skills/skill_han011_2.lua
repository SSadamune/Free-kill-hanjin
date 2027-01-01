-- HAN011 唐姬 · 诀别
--
-- 规则基线：docs/rules/standard-generals.md 汉区 HAN011、rulebook/events/death.md。
-- 与你势力相同的角色死亡时，其可以令另一名与你势力相同的角色获得其所有牌，
-- 或令该角色摸三张牌。死亡时结算，位于清牌之前；自己死亡也按同一势力定义
-- 适用（比较对象包含死者自身）。
--
-- 「其可以」的发动、选项和受益者均由死亡角色选择；本技能不硬编码只限他人。
local Invoke = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.invoke_targets"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local skill = fk.CreateSkill {
  name = "ziqiao__skill_han011_2",
}
skill.ziqiaoImplemented = true

local H = require "packages.hegemony.util"

local OPT_CARDS = "ziqiao__skill_han011_2-cards"
local OPT_DRAW = "ziqiao__skill_han011_2-draw"

--- 可选择的另一名同势力存活角色（排除死亡角色本人）。
---@param dying ServerPlayer
---@param owner ServerPlayer
---@return ServerPlayer[]
local function candidates(dying, owner)
  return table.filter(owner.room:getPresentPlayers(), function(p)
    return p ~= dying and p:isAlive() and not p:isRemoved()
      and H.compareKingdomWith(owner, p)
  end)
end

skill:addEffect(fk.Death, {
  global = true,
  anim_type = "support",
  can_trigger = function(self, event, target, player, data)
    return player:hasSkill(skill.name, false, true)
      and (target == player or player:hasShownSkill(skill.name))
      and H.compareKingdomWith(player, target)
      and #candidates(target, player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local tos = Invoke.ask(room, target, {
      min_num = 1,
      max_num = 1,
      targets = candidates(target, player),
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han011_2-target",
      invoke_prompt = "#ziqiao__skill_han011_2-invoke",
    })
    local to = tos[1]
    if to == nil or to == target or not to:isAlive() or to:isRemoved() then return false end
    if not H.compareKingdomWith(player, to) then return false end

    local choices = { OPT_DRAW }
    if #target:getCardIds("he") > 0 then table.insert(choices, 1, OPT_CARDS) end
    local choice = Selection.askOption(room, target, {
      choices = choices,
      all_choices = { OPT_CARDS, OPT_DRAW },
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han011_2-choice",
    })
    if choice ~= OPT_CARDS and choice ~= OPT_DRAW then return false end
    event:setCostData(self, { choice = choice, to = to, ziqiaoInvoker = target.id })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local to = cost.to
    if to == nil or not to:isAlive() or to:isRemoved() then return end

    if cost.choice == OPT_CARDS then
      -- 死亡时清牌之前：获得死者手牌区和装备区里的所有牌。
      local cards = target:getCardIds("he")
      if #cards > 0 then
        room:moveCardTo(cards, Card.PlayerHand, to, fk.ReasonPrey,
          skill.name, nil, false, target)
      end
    elseif cost.choice == OPT_DRAW then
      to:drawCards(3, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_han011_2"] = "诀别",
  [":ziqiao__skill_han011_2"] = "与你势力相同的角色死亡时，其可以令另一名与你势力相同的角色获得其所有牌或摸三张牌。",
  ["#ziqiao__skill_han011_2-invoke"] = "诀别：是否令一名同势力角色获得你的所有牌或摸三张牌",
  ["#ziqiao__skill_han011_2-choice"] = "诀别：选择获得其所有牌，或令其摸三张牌",
  ["#ziqiao__skill_han011_2-target"] = "诀别：选择另一名与你势力相同的角色",
  [OPT_CARDS] = "获得其所有牌",
  [OPT_DRAW] = "令其摸三张牌",
}

return skill
