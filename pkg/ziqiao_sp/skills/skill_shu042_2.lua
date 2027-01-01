-- SHU042 张星彩 · 翊善
-- 当你和其他角色相互<助战>后，你可以与其各摸一张牌。
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu042_2",
}
skill.ziqiaoImplemented = true

local function partnerOf(room, player, data)
  if data == nil or data.entry == nil or data.entry.support == nil or data.use == nil or data.use.from == nil then
    return nil
  end
  local supporter = room:getPlayerById(data.entry.support.player)
  local user = data.use.from
  if supporter == nil or user == supporter then return nil end
  if user == player then return supporter end
  if supporter == player then return user end
  return nil
end

skill:addEffect(Adaptation.SupportFinished, {
  anim_type = "drawcard",
  can_trigger = function(self, event, target, player, data)
    if not player:hasSkill(skill.name) or not SP.present(player) then return false end
    return partnerOf(player.room, player, data) ~= nil
  end,
  on_cost = function(self, event, target, player, data)
    local other = partnerOf(player.room, player, data)
    if not other then return false end
    if player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu042_2-invoke:" .. other.id,
    }) then
      event:setCostData(self, { other = other })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local other = (event:getCostData(self) or {}).other
    if SP.present(player) then
      player:drawCards(1, skill.name)
    end
    if other and SP.present(other) then
      other:drawCards(1, skill.name)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu042_2-invoke"] = "翊善：你可以与 %src 各摸一张牌",
}

return skill
