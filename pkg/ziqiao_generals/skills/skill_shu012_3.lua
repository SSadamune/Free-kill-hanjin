local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_card_skills"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
local Privileges = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.landlord_privileges"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_shu012_3",
  tags = { Skill.DeputyPlace },
}
skill.ziqiaoImplemented = true

local GUANXING = "ziqiao__skill_shu004_1"
local INSTANCE = GUANXING .. "_chengzhi"
local BONUS = "ziqiao__skill_shu012_3-guanxing-bonus"

-- 地主直接获得的〖承志〗不依附实际副将，发动其〖观星〗也不明置副将。
SameName.addCardInstance(GUANXING, INSTANCE, function(player)
  if Privileges.hasExtraSkill(player, skill.name) then return nil end
  return Exchange.actualGeneral(player, true)
end)

local function sync(player, lost)
  local room = player.room
  local source = Fk.skills[skill.name]
  local deputy = Exchange.actualGeneral(player, true)
  local extra = Privileges.hasExtraSkill(player, skill.name)
  local shown = extra or Exchange.isRevealed(player, true)
  local available = not (lost or player.dead) and (extra or Exchange.cardProvidesSkill(room, deputy, skill.name))
    and (not shown or player:hasSkill(source, true, true))
  local main = Exchange.publicGeneral(player, false)
  local mainProvides = Exchange.isRevealed(player, false) and Exchange.cardProvidesSkill(room, main, GUANXING)
  local bonus = available and shown and mainProvides and SameName.historyKey(player, main, GUANXING) or 0
  if player:getMark(BONUS) ~= bonus then room:setPlayerMark(player, BONUS, bonus) end

  local instance = Fk.skills[INSTANCE]
  local wantFake = available and not shown and not mainProvides
  local wantReal = available and shown and not mainProvides
  if player:isFakeSkill(instance) and not wantFake then
    if table.contains(player.prelighted_skills, instance) then player:prelightSkill(instance, false) end
    player:loseFakeSkill(instance)
  end
  local hasReal = table.contains(player.derivative_skills[source] or {}, instance)
  if wantReal and not hasReal then
    room:handleAddLoseSkills(player, INSTANCE, source, false, true)
  elseif hasReal and not wantReal then
    Cards.detachSource(room, player, INSTANCE, source, true)
  end
  if wantFake and not player:isFakeSkill(instance) then player:addFakeSkill(instance) end
end

-- The card ledger synchronizes after general changes, reveals, hides and attached skill changes.
Cards.addChangeListener(function(room)
  for _, player in ipairs(room.players) do sync(player) end
end)

skill:addEffect(fk.EventAcquireSkill, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data.skill.name == skill.name
  end,
  on_refresh = function(self, event, target, player) sync(player) end,
})

skill:addLoseEffect(function(self, player) sync(player, true) end)

Fk:loadTranslationTable {
  ["ziqiao__skill_shu012_3"] = "承志",
  [":ziqiao__skill_shu012_3"] = "副将技（☯️-1），若你的主将拥有“观星”，则该技能卜算牌数+2，否则你拥有“观星”。",
}

return skill
