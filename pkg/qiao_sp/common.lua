-- SP 分包共享辅助：首次明置登记、在场查询、装备副类别计数与回合失牌计数。
local Adaptation = require "packages.qiao.pkg.qiao_mode.rules.adaptation"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local RemovedTargets = require "packages.qiao.pkg.qiao_mode.rules.removed_targets"

local M = {}

M.LOST_COUNT_MARK = "qiao_sp_lost_count-turn"

function M.present(player)
  return RemovedTargets.isPresent(player)
end

--- 统计角色装备区实体牌覆盖的不同副类别数（双副类别坐骑同时计进攻、防御坐骑）。
function M.equipSubtypeCount(player)
  if player == nil then return 0 end
  local qiaoCards = Fk.packages.qiao_cards and Fk.packages.qiao_cards.qiao_cards
  local seen, count = {}, 0
  for _, id in ipairs(player:getCardIds(Player.Equip)) do
    local card = player:getVirtualEquip(id) or Fk:getCardById(id)
    if card then
      if qiaoCards and qiaoCards.isDualMount(card) then
        for _, subtype in ipairs({ Card.SubtypeOffensiveRide, Card.SubtypeDefensiveRide }) do
          if not seen[subtype] then
            seen[subtype] = true
            count = count + 1
          end
        end
      elseif card.sub_type and not seen[card.sub_type] then
        seen[card.sub_type] = true
        count = count + 1
      end
    end
  end
  return count
end

function M.isGujun(room, player)
  return Adaptation.conditionSatisfied(room, player, "gujun")
end

-- 首次明置窗口：在 fk.GeneralShown 完成原有触发（含溢出转野）后立即锁定该武将牌的
-- 本局首次明置资格；在对应的 fk.GeneralRevealed（优先于 heg_rule 天然标记）消费一次。
local firstReveal = {}
local specs = {}
local rooms = setmetatable({}, { __mode = "k" })

function firstReveal.register(general, skillName, condition)
  specs[general] = { skill = skillName, condition = condition }
end

function firstReveal.install(room)
  if room == nil or rooms[room] then return end
  local state = { seen = {}, pending = {} }
  rooms[room] = state

  local original = room.logic.trigger
  function room.logic:trigger(event, player, data, refreshOnly)
    local result, triggered = original(self, event, player, data, refreshOnly)
    if event == fk.GeneralShown and not refreshOnly and player and type(data) == "table" then
      for _, key in ipairs({ "m", "d" }) do
        local general = data[key]
        local spec = general and specs[general]
        if spec and not state.seen[general] then
          state.seen[general] = true
          local skill = Fk.skills[spec.skill]
          local eligible = not player.dead
            and not player:isRemoved()
            and Exchange.cardProvidesSkill(room, general, spec.skill)
            and skill ~= nil and skill:isEffectable(player)
            and (not spec.condition or spec.condition(room, player))
          if eligible then
            state.pending[general] = { player = player, skill = spec.skill }
          end
        end
      end
    end
    return result, triggered
  end
end

function firstReveal.isPending(player, general, skillName)
  if player == nil or player.dead or player:isRemoved() then return false end
  local state = rooms[player.room]
  local entry = state and state.pending[general]
  return entry ~= nil and entry.player == player and entry.skill == skillName
end

function firstReveal.consume(player, general, skillName)
  if not firstReveal.isPending(player, general, skillName) then return false end
  rooms[player.room].pending[general] = nil
  return true
end

M.firstReveal = firstReveal

return M
