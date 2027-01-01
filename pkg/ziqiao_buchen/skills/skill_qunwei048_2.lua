local skill = fk.CreateSkill { name = "ziqiao__skill_qunwei048_2" }
skill.ziqiaoImplemented = true
local H = require "packages.hegemony.util"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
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
  -- 有大势力时，双暗的张鲁本人和其他未定势力角色也都是小势力角色。
  if not (big or H.isSmallKingdomPlayer(p)) then return {} end
  return table.filter(p.room:getPresentPlayers(), big and H.isBigKingdomPlayer or H.isSmallKingdomPlayer)
end
local key = "ziqiao_guian_kingdoms"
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
        event.ziqiao_guian_changed = previous ~= nil and e ~= fk.GameStart
      end
    end,
    can_trigger = function(self, event, target, p)
      -- 起手牌移动时可能已记录初始集合。开局特例只在 GameStart 询问一次。
      if e == fk.GameStart then
        return Locked.canUseOpeningSkill(p, skill.name) and #candidates(p) > 0
      end
      return event.ziqiao_guian_changed and p:hasSkill(skill.name) and #candidates(p) > 0
    end,
    on_cost = function(self, event, target, p)
      local tos = p.room:askToChoosePlayers(
        p,
        { targets = candidates(p), min_num = 1, max_num = 2, cancelable = true,
          skill_name = skill.name, prompt = "#ziqiao__guian-target",
          extra_data = { ziqiao_ai_target_effect = { kind = "draw" } },
        }
      )
      if #tos > 0 then
        if e == fk.GameStart then Selection.confirm(p.room, p) end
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
  ["#ziqiao__guian-target"] = "归安：选择一至两名势力大小与你相同的角色，各摸一张牌",
}
return skill
