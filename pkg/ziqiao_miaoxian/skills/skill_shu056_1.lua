local Markers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.marker_cards"
local Visibility = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_visibility"
local First = require("packages.ziqiao_hanjin.pkg.ziqiao_sp.common").firstReveal
local skill = fk.CreateSkill { name = "ziqiao__skill_shu056_1", tags = { Skill.Compulsory } }
local general, pile = "ziqiao_heg__shu056", "$ziqiao_qian"
Markers.register(skill.name, pile)
First.register(general, skill.name)
skill:addEffect("visibility", Visibility.privatePile(pile))

local function add(effect, player, n)
  local room = player.room
  local source = Markers.chooseForSkill(player, effect, skill.name)
  if not source then return end
  Markers.put(player, source, skill.name, room:getNCards(n), false)
  local holder = source.holder or player
  local ids = Markers.cards(holder, source, pile)
  local count = #ids - 5
  if count <= 0 then return end
  local chosen = room:askToChooseCardsAndChoice(holder, {
    cards = ids, min_num = count, max_num = count, choices = { "OK" },
    skill_name = skill.name, prompt = "#ziqiao-yunzhuan:::" .. count,
  })
  local remaining = table.simpleClone(ids)
  if #chosen ~= count or not table.every(chosen, function(id) return table.removeOne(remaining, id) end) then
    chosen = table.slice(ids, 1, count + 1)
  end
  room:moveCardTo(chosen, Card.DiscardPile, nil, fk.ReasonPutIntoDiscardPile, skill.name, nil, true, holder)
end

skill:addEffect(fk.GeneralRevealed, {
  global = true, anim_type = "special",
  can_trigger = function(self, event, target, player)
    return target == player and First.isPending(player, general, skill.name)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player)
    if First.consume(player, general, skill.name) then add(self, player, 8) end
  end,
})

for _, timing in ipairs({ fk.Damage, fk.Damaged }) do
  skill:addEffect(timing, {
    anim_type = "special",
    can_trigger = function(self, event, target, player)
      return target == player and player:hasSkill(skill.name)
    end,
    on_use = function(self, event, target, player) add(self, player, 1) end,
  })
end

Fk:loadTranslationTable {
  [pile] = "签",
  ["#ziqiao-yunzhuan"] = "运转：选择 %arg 张“签”移去，保留五张",
}
return skill
