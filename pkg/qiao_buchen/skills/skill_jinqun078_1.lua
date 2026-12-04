local Placement = require "packages.qiao.pkg.qiao_mode.rules.mount_placement"
local skill = fk.CreateSkill { name = "qiao__skill_jinqun078_1", tags = { Skill.Compulsory } }
skill.qiaoImplemented = true
local function equipments(room, data, p)
  local ids = {}
  for _, m in ipairs(data) do
    if m.from and m.from ~= p and m.toArea == Card.DiscardPile then
      for _, info in ipairs(m.moveInfo) do
        if
          (
            info.fromArea == Card.PlayerHand
            or info.fromArea == Card.PlayerEquip
            or info.fromArea == Card.PlayerSpecial
            or info.fromArea == Card.PlayerJudge
          )
          and Fk:getCardById(info.cardId).type == Card.TypeEquip
          and room:getCardArea(info.cardId) == Card.DiscardPile
        then
          table.insertIfNeed(ids, info.cardId)
        end
      end
    end
  end
  return ids
end
local function discardEquip(p, n)
  local ids = table.filter(p:getCardIds("e"), function(id) return not p:prohibitDiscard(id) end)
  n = math.min(#ids, n)
  if n == 0 then return {} end
  if n < #ids then
    ids = p.room:askToChooseCards(
      p,
      {
        target = p,
        flag = { card_data = { { "$Equip", ids } } },
        min = n,
        max = n,
        cancelable = false,
        skill_name = skill.name,
        prompt = "#qiao_kongyin-discard:::" .. skill.name .. ":" .. n,
      }
    )
  end
  p.room:throwCard(ids, skill.name, p, p)
  return table.filter(ids, function(id) return not table.contains(p:getCardIds("e"), id) end)
end
skill:addEffect(fk.AfterCardsMove, {
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and #equipments(p.room, data, p) > 0
  end,
  on_use = function(self, event, target, p, data)
    local room, ids = p.room, equipments(p.room, data, p)
    while not p.dead and #ids > 0 do
      local id = ids[1]
      if #ids > 1 then
        id = room:askToChooseCard(
          p,
          {
            target = p,
            flag = { card_data = { { "$DiscardPile", ids } } },
            skill_name = skill.name,
            prompt = "#qiao_kongyin-next",
          }
        )
      end
      if not table.removeOne(ids, id) then break end
      if room:getCardArea(id) == Card.DiscardPile then
        Placement.put(room, p, id, skill.name, p)
      end
      ids = table.filter(ids, function(i) return room:getCardArea(i) == Card.DiscardPile end)
    end
    if not p.dead then discardEquip(p, math.max(0, #p:getCardIds("e") - 2)) end
  end,
})
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return target == p and p:hasSkill(skill.name) and p.phase == Player.Discard and #p:getCardIds("e") > 0
  end,
  on_use = function(self, event, target, p)
    for _ in ipairs(discardEquip(p, #p:getCardIds("e"))) do
      if p.dead then break end
      if
        p.room:askToChoice(p, { choices = { "draw1", "qiao_kongyin_limit" }, skill_name = skill.name }) == "draw1"
      then
        p:drawCards(1, skill.name)
      else
        p.room:addPlayerMark(p, "qiao_kongyin-turn", 1)
      end
    end
  end,
})
skill:addEffect("maxcards", {
  correct_func = function(self, p) return p:getMark("qiao_kongyin-turn") end,
})
Fk:loadTranslationTable {
  ["#qiao_kongyin-next"] = "空吟：选择下一张置入装备区的牌",
  ["qiao_kongyin_limit"] = "本回合手牌上限+1",
}

return skill
