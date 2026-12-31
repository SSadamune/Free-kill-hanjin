local H = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_qun234_2" }

local function hasRemovableDeputy(player)
  local dep = Exchange.actualGeneral(player, true)
  return dep ~= nil and dep ~= ""
    and not Exchange.isSoldier(dep)
    and not Exchange.isLordPosition(player, true)
end

local function taglessDeputySkills(room, depName, recipient)
  local out = {}
  local general = Fk.generals[depName]
  if not general then return out end
  for _, sname in ipairs(general:getSkillNameList(true)) do
    if sname ~= skill.name and Exchange.cardProvidesSkill(room, depName, sname) then
      local sk = Fk.skill_skels[sname]
      local text = Fk:translate(":" .. sname, "zh_CN")
      if sk and #(sk.tags or {}) == 0
        and not text:match("^[^，。]+技，")
        and not recipient:hasSkill(sname, true) then
        table.insertIfNeed(out, sname)
      end
    end
  end
  return out
end

skill:addEffect(fk.EnterDying, {
  anim_type = "defensive",
  can_trigger = function(self, event, target, player, data)
    local room = player.room
    return target == player and SP.present(player) and player:hasSkill(skill.name)
      and room.current ~= nil and room.current ~= player and SP.present(room.current)
      and hasRemovableDeputy(player)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun234_2-invoke:" .. player.room.current.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cur = room.current
    local dep = Exchange.actualGeneral(player, true)
    if not hasRemovableDeputy(player) then return end
    local candidates = cur and SP.present(cur) and taglessDeputySkills(room, dep, cur) or {}

    H.removeGeneral(player, true)
    if SP.present(player) and player.hp < 1 then
      room:recover {
        who = player,
        num = 1 - player.hp,
        recoverBy = player,
        skillName = skill.name,
      }
    end

    if not cur or not SP.present(cur) or #candidates == 0 then return end
    local choices = table.simpleClone(candidates)
    table.insert(choices, "Cancel")
    local pick = room:askToChoice(cur, {
      choices = choices,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun234_2-gain:" .. player.id,
      detailed = true,
    })
    if pick and pick ~= "Cancel" then
      room:handleAddLoseSkills(cur, pick, nil, true, false)
      if SP.present(player) and player.hp < player.maxHp then
        room:recover {
          who = player,
          num = player.maxHp - player.hp,
          recoverBy = cur,
          skillName = skill.name,
        }
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_qun234_2-invoke"] = "示恭：是否移除副将并回复体力至1点（%src 可选获该武将牌一项无标签技能并令你回复至上限）？",
  ["#ziqiao__skill_qun234_2-gain"] = "示恭：你可以获得被移除武将牌的一个无标签技能，并令 %src 回复体力至上限",
}

return skill
