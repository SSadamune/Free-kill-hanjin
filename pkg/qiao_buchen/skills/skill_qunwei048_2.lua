local skill = fk.CreateSkill { name = "qiao__skill_qunwei048_2" }
skill.qiaoImplemented = true
local H = require "packages.hegemony.util"
local function state(room)
  local big = {}
  for _, to in ipairs(room:getPresentPlayers()) do
    if H.isBigKingdomPlayer(to) then table.insertIfNeed(big, H.getKingdom(to)) end
  end
  table.sort(big)
  return table.concat(big, "|")
end
local function candidates(p)
  local big = H.isBigKingdomPlayer(p)
  -- 暗将的公开势力可能是 unknown，但仍按大/小势力属于小势力；
  -- 不能仅因 kingdom 未知就清空候选。
  if not (big or H.isSmallKingdomPlayer(p)) then return {} end
  return table.filter(
    p.room:getPresentPlayers(),
    function(to)
      return to.kingdom ~= "unknown"
        and (big and H.isBigKingdomPlayer(to) or not big and H.isSmallKingdomPlayer(to))
    end
  )
end
local key = "qiao_guian_kingdoms"
for _, e in ipairs({
  fk.GameStart,
  fk.GeneralRevealed,
  fk.GeneralHidden,
  fk.AfterPropertyChange,
  fk.Death,
  fk.AfterCardsMove,
  H.PlayerRemoved,
  fk.TurnStart,
}) do
  skill:addEffect(e, {
    global = true,
    can_refresh = function(self, event, target, p) return p == p.room.players[1] end,
    on_refresh = function(self, event, target, p)
      local now, previous = state(p.room), p.room:getTag(key)
      if previous ~= now then
        p.room:setTag(key, now)
        event.qiao_guian_changed = previous ~= nil and e ~= fk.GameStart
      end
    end,
    can_trigger = function(self, event, target, p)
      return event.qiao_guian_changed and p:hasSkill(skill.name) and #candidates(p) > 0
    end,
    on_cost = function(self, event, target, p)
      local tos = p.room:askToChoosePlayers(
        p,
        { targets = candidates(p), min_num = 1, max_num = 2, cancelable = true,
          skill_name = skill.name, prompt = "#qiao__guian-target",
          extra_data = { qiao_ai_target_effect = { kind = "draw" } },
        }
      )
      if #tos > 0 then
        event:setCostData(self, { tos = tos })
        return true
      end
    end,
    on_use = function(self, event, target, p)
      local tos = event:getCostData(self).tos
      p.room:sortByAction(tos)
      for _, to in ipairs(tos) do
        if not to.dead then to:drawCards(1, skill.name) end
      end
    end,
  })
end

Fk:loadTranslationTable {
  ["#qiao__guian-target"] = "归安：选择一至两名势力大小与你相同的角色，各摸一张牌",
}
return skill
