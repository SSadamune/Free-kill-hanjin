local skill = fk.CreateSkill { name = "ziqiao__skill_shuhan058_1" }
skill.ziqiaoImplemented = true
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.util"
local H = require "packages.hegemony.util"
local F = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_formation"
local Derived = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.derived_skills"
local pile = "ziqiao_zilei_assets"
skill.derived_piles = { pile }
local function full(p)
  local types = {}
  for _, id in ipairs(p:getPile(pile)) do
    table.insertIfNeed(types, Fk:getCardById(id).type)
  end
  return #types == 3
end
local function refresh(room)
  local owners = table.filter(
    room:getPresentPlayers(),
    function(p) return p:hasShownSkill(skill.name) and full(p) end
  )
  local source, flying = Fk.skills[skill.name], Fk.skills[F.FEIYING_SKILL]
  for _, to in ipairs(room.players) do
    local has = table.contains(to.derivative_skills[source] or {}, flying)
    local providers = {}
    if not to.dead and not to:isRemoved() then
      for _, p in ipairs(owners) do
        if B.same(p, to) then table.insert(providers, p.id) end
      end
    end
    local want = #providers > 0
    if want and not has then
      if to:hasSkill(flying, true, true) then
        to:addSkill(flying, source)
      else
        room:handleAddLoseSkills(to, F.FEIYING_SKILL, source, false, true)
      end
    elseif has and not want then
      room:handleAddLoseSkills(to, "-" .. F.FEIYING_SKILL, source, false, true)
    end
    if want then Derived.record(to, F.FEIYING_SKILL, skill.name, skill.name, providers) end
  end
  F.refreshLayers(room)
end
for _, e in ipairs({
  fk.AfterCardsMove,
  fk.GeneralRevealed,
  fk.GeneralHidden,
  fk.AfterPropertyChange,
  fk.Death,
  H.PlayerRemoved,
  fk.EventLoseSkill,
  fk.EventAcquireSkill,
}) do
  skill:addEffect(e, {
    global = true,
    can_refresh = function(self, event, target, p)
      return p == p.room.players[1]
        and not p.room:getTag("ziqiao_zilei_busy")
        and table.find(
          p.room.players,
          function(to) return #to:getPile(pile) > 0 or table.contains(to.derivative_skills[Fk.skills[skill.name]] or {}, Fk.skills[F.FEIYING_SKILL]) end
        )
    end,
    on_refresh = function(self, event, target, p)
      p.room:setTag("ziqiao_zilei_busy", true)
      refresh(p.room)
      p.room:setTag("ziqiao_zilei_busy", nil)
    end,
  })
end
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p:hasSkill(skill.name)
      and (p == target or p:hasShownSkill(skill.name))
      and B.same(p, target)
      and (target.phase == Player.Start or target.phase == Player.Finish)
      and not target:isNude()
  end,
  on_cost = function(self, event, target, p)
    local ids = p.room:askToCards(
      target,
      {
        min_num = 1,
        max_num = 2,
        include_equip = true,
        cancelable = true,
        skill_name = skill.name,
        prompt = "#ziqiao_zilei-put::" .. p.id,
      }
    )
    if #ids > 0 then
      event:setCostData(self, { cards = ids, ziqiaoInvoker = target.id })
      return true
    end
  end,
  on_use = function(self, event, target, p)
    local old = table.simpleClone(p:getPile(pile))
    p:addToPile(pile, event:getCostData(self).cards, true, skill.name, target)
    old = table.filter(old, function(id) return table.contains(p:getPile(pile), id) end)
    if #old == 0 or target.dead then return end
    local ids = p.room:askToChooseCards(
      target,
      {
        target = p,
        flag = { card_data = { { pile, old } } },
        min = 1,
        max = 1,
        cancelable = true,
        skill_name = skill.name,
        prompt = "#ziqiao_zilei-take",
      }
    )
    if #ids == 1 then p.room:obtainCard(target, ids, true, fk.ReasonJustMove, target, skill.name) end
  end,
})
Fk:loadTranslationTable {
  ["ziqiao_zilei_assets"] = "赀",
  ["#ziqiao_zilei-put"] = "赀累：你可以将一至两张牌置于 %dest 的武将牌上作为“赀”，然后可以获得另一张原有的“赀”",
  ["#ziqiao_zilei-take"] = "赀累：你可以获得一张原有的“赀”",
}

return skill
