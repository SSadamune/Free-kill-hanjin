-- SHU042 张星彩 · 掠阵
-- 锁定技，与你势力相同的角色使用黑色【杀】具有<助战→需先弃置一张基本牌才能响应>，
-- 若为你本回合使用或<助战>的首张【杀】，此【杀】无视次数。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local H = require "packages.hegemony.util"
local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.adaptation"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu042_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local ENTRY_ID = "ziqiao__skill_shu042_1_zhuzhan"

local function isRevealedSkill(player)
  local actual = Fk.skills[skill.name]
  return actual == nil or not player:isFakeSkill(actual)
end

skill:addEffect(fk.PreCardUse, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or target == nil or data == nil or data.card == nil then
      return false
    end
    if data.card.trueName ~= "slash" or data.card.color ~= Card.Black then
      return false
    end
    if target == player then
      return player:hasSkill(skill.name)
    end
    return player:hasShownSkill(skill.name) and H.compareKingdomWith(player, target)
  end,
  on_cost = function(self, event, target, player, data)
    if isRevealedSkill(player) then return true end
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu042_1-reveal",
    })
  end,
  on_use = function(self, event, target, player, data)
    local exists = false
    for _, entry in ipairs(Adaptation.getEntries(data.card, data)) do
      if entry.id == ENTRY_ID then
        exists = true
        break
      end
    end
    if not exists then
      Adaptation.addEntry(data, {
        id = ENTRY_ID,
        condition = "zhuzhan",
        effect = "discard_basic_to_respond",
      })
    end
    if target == player and player:getMark(SP.ZXC_SLASH_SPENT) == 0 then
      data.extraUse = true
    end
  end,
})

skill:addEffect("targetmod", {
  bypass_times = function(self, player, s, scope, card, to)
    if player ~= nil and card ~= nil and card.trueName == "slash" and card.color == Card.Black
      and PublicSkills.isShown(player, skill.name) and player:getMark(SP.ZXC_SLASH_SPENT) == 0 then
      return true
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu042_1-reveal"] = "掠阵：是否明置并为这张黑色【杀】附加〈助战→需先弃置一张基本牌才能响应〉？",
  ["#ziqiao__skill_shu042_1-discard"] = "掠阵：弃置一张基本牌，否则你不能响应此【杀】",
}

return skill
