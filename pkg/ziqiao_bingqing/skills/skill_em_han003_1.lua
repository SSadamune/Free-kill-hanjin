local Han = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_han"
local I = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.interaction"
local skill = fk.CreateSkill { name = Han.skill }
skill.ziqiaoImplemented = true
skill:addLoseEffect(function(self, lord) Han.remove(lord.room, lord) end)
skill:addEffect(fk.Death, {
  global = true,
  can_refresh = function(self, event, target, p) return target == p and next(Han.owners(p)) ~= nil end,
  on_refresh = function(self, event, target, p) Han.remove(p.room, p) end,
})
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p, data)
    return p:hasShownSkill(skill.name) and
      ((p == target and data.phase == Player.Start and #p.room:getPresentPlayers() >= #Han.cards(p))
      or (data.phase == Player.Finish and Han.collected(p, target)))
  end,
  on_cost = function(self, event, target, p, data)
    if data.phase == Player.Finish then return true end
    local cards, chosen, room = Han.cards(p), {}, p.room
    local remaining = table.simpleClone(room:getPresentPlayers())
    for i, name in ipairs(cards) do
      local q = I.choosePlayers(room, p, remaining, skill.name, 1, i == 1, "#ziqiao-zhongping-give:::" .. name)[1]
      if not q or not table.removeOne(remaining, q) then return false end
      table.insert(chosen, q)
    end
    event:setCostData(self, {holders = chosen})
    return true
  end,
  on_use = function(self, event, target, p, data)
    local room = p.room
    if data.phase == Player.Start then
      Han.distribute(room, p, event:getCostData(self).holders)
    elseif Han.collected(p, target) then
      local sources = room:getPresentPlayers()
      room:sortByAction(sources)
      for _, q in ipairs(sources) do
        local ids = q:getCardIds("hej")
        if #ids > 0 and q:isAlive() and not q:isRemoved() and not target.dead and not target:isHandAreaSealed() then
          local id = room:askToChooseCard(target, {target = q, flag = "hej", skill_name = skill.name})
          if table.contains(q:getCardIds("hej"), id) then room:obtainCard(target, id, false, fk.ReasonPrey, target, skill.name) end
        end
      end
      room:handleAddLoseSkills(p, "-" .. skill.name)
    end
  end,
})
skill:addEffect(fk.Damage, {
  can_trigger = function(self, event, target, p, data)
    return p:hasShownSkill(skill.name) and p:getMark("ziqiao_zhongping_disabled-turn") == 0
      and data.from ~= data.to and Han.holds(p, data.from) and Han.holds(p, data.to)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    if data.damage == 1 then p.room:setPlayerMark(p, "ziqiao_zhongping_disabled-turn", 1) end
    if not data.from.dead then data.from:drawCards(1, skill.name) end
    if not p.dead then p:drawCards(1, skill.name) end
  end,
})
skill:addEffect(fk.Death, {
  can_refresh = function(self, event, target, p, data)
    return p:hasShownSkill(skill.name) and data.killer and data.killer ~= target
      and Han.holds(p, target) and Han.holds(p, data.killer)
  end,
  on_refresh = function(self, event, target, p, data)
    -- 在死者清标记前记录二人属于同一面大旗，技能卡归属留到死亡后再改。
    data.ziqiao_zhongping_lord = p
  end,
})
skill:addEffect(fk.Deathed, {
  can_trigger = function(self, event, target, p, data)
    return data.ziqiao_zhongping_lord == p and not p:isRemoved() and p:hasShownSkill(skill.name)
      and not data.killer.dead and not data.killer:isRemoved()
      and Han.holds(p, target) and Han.holds(p, data.killer)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data) Han.transfer(p.room, p, target, data.killer) end,
})
Fk:loadTranslationTable {
  ["@ziqiao_zhongping_cards"] = "曲衡铨",
  ["#ziqiao-zhongping-give"] = "宇内曲衡铨：选择获得〖%arg〗技能卡的角色",
}
return skill
