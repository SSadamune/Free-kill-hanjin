-- WEI042 杨修 · 揣合
-- 出牌阶段限一次，你可以将一名角色场上的一张牌置于牌堆顶并视为对任意名角色使用【五谷丰登】，
-- 然后不为此牌目标的其他角色依次可以将一张黑色手牌当【杀】对你使用。
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei042_1",
}
skill.ziqiaoImplemented = true

skill:addEffect("active", {
  anim_type = "control",
  prompt = "#ziqiao__skill_wei042_1-prompt",
  card_num = 0,
  target_num = 1,
  max_phase_use_time = 1,
  can_use = function(self, player)
    local room = Fk:currentRoom()
    if player:usedSkillTimes(skill.name, Player.HistoryPhase) > 0 then return false end
    local ag = Fk:cloneCard("ziqiao__amazing_grace")
    ag.skillName = skill.name
    if player:prohibitUse(ag) then return false end
    return table.find(room:getPresentPlayers(), function(p)
      return #p:getCardIds("ej") > 0
    end) ~= nil
  end,
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and #to_select:getCardIds("ej") > 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local fieldOwner = effect.tos and effect.tos[1]
    if not player or not SP.present(player) or not fieldOwner or #fieldOwner:getCardIds("ej") == 0 then
      return
    end
    local cid = room:askToChooseCard(player, {
      target = fieldOwner,
      flag = "ej",
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei042_1-top:" .. fieldOwner.id,
    })
    if cid and table.contains(fieldOwner:getCardIds("ej"), cid) then
      room:moveCards({
        ids = { cid },
        from = fieldOwner,
        toArea = Card.DrawPile,
        moveReason = fk.ReasonPut,
        skillName = skill.name,
        proposer = player,
        moveVisible = true,
        drawPilePosition = 1,
      })
    end
    if not SP.present(player) then return end

    local ag = Fk:cloneCard("ziqiao__amazing_grace")
    ag.skillName = skill.name
    local legalTargets = table.filter(room:getPresentPlayers(), function(p)
      return not player:isProhibited(p, ag)
    end)
    if #legalTargets == 0 or player:prohibitUse(ag) then return end

    local chosen = room:askToChoosePlayers(player, {
      min_num = 1,
      max_num = #legalTargets,
      targets = legalTargets,
      skill_name = skill.name,
      cancelable = false,
      prompt = "#ziqiao__skill_wei042_1-targets",
    })
    if not chosen or #chosen == 0 then return end
    room:sortByAction(chosen)

    local targetIds = {}
    for _, t in ipairs(chosen) do
      targetIds[t.id] = true
    end
    room:useVirtualCard("ziqiao__amazing_grace", nil, player, chosen, skill.name)

    if not SP.present(player) then return end
    local nonTargets = table.filter(room:getPresentPlayers(), function(p)
      return p ~= player and not targetIds[p.id]
    end)
    room:sortByAction(nonTargets)
    for _, other in ipairs(nonTargets) do
      if not SP.present(player) then break end
      if SP.present(other) then
        local legalBlack = table.filter(other:getCardIds("h"), function(id)
          local c = Fk:getCardById(id)
          if not c or c.color ~= Card.Black then return false end
          local s = Fk:cloneCard("ziqiao__slash")
          s:addSubcard(id)
          s.skillName = skill.name
          return not other:prohibitUse(s) and other:canUseTo(s, player, { bypass_times = true })
        end)
        if #legalBlack > 0 then
          local picked = room:askToCards(other, {
            min_num = 1,
            max_num = 1,
            include_equip = false,
            pattern = tostring(Exppattern { id = legalBlack }),
            skill_name = skill.name,
            cancelable = true,
            prompt = "#ziqiao__skill_wei042_1-slash:" .. player.id,
          })
          if picked and #picked == 1 and table.contains(legalBlack, picked[1]) then
            local slash = Fk:cloneCard("ziqiao__slash")
            slash:addSubcard(picked[1])
            slash.skillName = skill.name
            room:useCard {
              from = other,
              tos = { player },
              card = slash,
              extraUse = true,
            }
          end
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei042_1-prompt"] = "揣合：选择一名场上有牌的角色，将其场上的一张牌置于牌堆顶并视为使用【五谷丰登】",
  ["#ziqiao__skill_wei042_1-top"] = "揣合：选择 %src 场上的一张牌置于牌堆顶",
  ["#ziqiao__skill_wei042_1-targets"] = "揣合：选择任意名角色作为【五谷丰登】的目标",
  ["#ziqiao__skill_wei042_1-slash"] = "揣合：你可以将一张黑色手牌当【杀】对 %src 使用",
}

return skill
