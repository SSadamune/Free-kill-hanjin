-- QUN024 张任 · 穿心
-- 使用【杀】/【决斗】造成伤害时，若实际翼从数（含 shared）<2，可从可用
-- 翼从中随机亮出至多三种并选一张；目标副将位置有真实武将牌才可变更，
-- 否则本次伤害+1且张任永久获得该翼从。
local Transform = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_chuanxin"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.commander_retinue"
local R = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instances"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.retinue_instance_sources"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun024_1",
}
skill.ziqiaoImplemented = true

local DAMAGE_CARDS = { slash = true, ["ziqiao__slash"] = true, duel = true, ["ziqiao__duel"] = true }

local function actualDeputy(target)
  local name = target.deputyGeneral
  if name == "anjiang" then name = target:getMark("__heg_deputy") end
  return type(name) == "string" and name ~= "" and name ~= "anjiang"
    and Fk.generals[name] ~= nil and not Commander.isSoldier(name)
end

local function grantToZhangRen(player, general)
  local skillName = S.skillFor(general)
  if skillName == nil then return end
  R.grant(player, {
    general = general,
    skill = skillName,
    origin = "granted",
  })
end

skill:addEffect(fk.DamageCaused, {
  can_trigger = function(self, event, target, player, data)
    if target ~= player or player.dead or data == nil or data.card == nil then
      return false
    end
    if not player:hasSkill(skill.name) then return false end
    if not DAMAGE_CARDS[data.card.trueName] then return false end
    if data.to == nil or data.to.dead then return false end
    -- 连环传导会保留原牌，决斗反胜也有伤害牌。另核对当前生效的目标，排除转移。
    local logic = player.room.logic
    if not logic:damageByCardEffect(true) then return false end
    local effect = logic:getCurrentEvent():findParent(GameEvent.CardEffect)
    if not effect or effect.data.to ~= data.to then return false end
    return R.count(player) < 2 and #Commander.randomRetinueCandidates(player.room) > 0
  end,
  on_cost = function(self, event, target, player, data)
    if not player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun024_1-invoke",
    }) then return false end
    local room = player.room
    local candidates = Commander.randomRetinueCandidates(room)
    if #candidates == 0 then return false end
    local list = room:tableRandomPick(candidates, math.min(3, #candidates))
    room:sendLog {
      type = "#ZiqiaoChuanxinReveal" .. #list, from = player.id,
      arg = list[1], arg2 = list[2], arg3 = list[3],
    }
    local choices = table.map(list, S.skillFor)
    local chosenSkill = room:askToChoice(player, {
      choices = choices,
      detailed = true,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_qun024_1-choose",
      cancelable = false,
    })
    local chosen = table.find(list, function(general) return S.skillFor(general) == chosenSkill end)
    if chosen == nil or not table.contains(Commander.randomRetinueCandidates(room), chosen) then
      return false
    end
    room:sendLog { type = "#ZiqiaoChuanxinChosen", from = player.id, arg = chosen }
    event:setCostData(self, { general = chosen })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local cost = event:getCostData(self) or {}
    local general = cost.general
    if general == nil or data.to == nil then return end
    local victim = data.to
    local changed = false
    if actualDeputy(victim) then
      local choice = player.room:askToChoice(victim, {
        choices = { "change", "refuse" },
        -- 复用详细选项的只读行，展示翼从原文，回包仍只有变更和拒绝。
        all_choices = { S.skillFor(general), "change", "refuse" },
        detailed = true,
        skill_name = skill.name,
        prompt = "#ziqiao__skill_qun024_1-change",
        cancelable = false,
      })
      if choice == "change" then
        local ok = Transform.replaceDeputy(player.room, victim, general, skill.name)
        if ok then
          S.syncPlayer(victim)
          changed = true
        end
      end
    end
    if not changed then
      data.damage = (data.damage or 0) + 1
      grantToZhangRen(player, general)
    end
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_qun024_1"] = "穿心",
  ["#ziqiao__skill_qun024_1-invoke"] = "穿心：可亮出三种翼从并选择一张",
  ["#ziqiao__skill_qun024_1-choose"] = "穿心：选择一个翼从技能",
  ["#ziqiao__skill_qun024_1-change"] = "穿心：是否将副将变更为下列翼从？若拒绝，此伤害+1且张任本局拥有此翼从。",
  ["#ZiqiaoChuanxinReveal1"] = "%from 亮出了翼从 %arg",
  ["#ZiqiaoChuanxinReveal2"] = "%from 亮出了翼从 %arg、%arg2",
  ["#ZiqiaoChuanxinReveal3"] = "%from 亮出了翼从 %arg、%arg2、%arg3",
  ["#ZiqiaoChuanxinChosen"] = "%from 选择了翼从 %arg",
  ["change"] = "变更副将",
  ["refuse"] = "拒绝",
}

return skill
