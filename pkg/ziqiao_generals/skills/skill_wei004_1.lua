-- WEI004 张辽 · 突袭
--
-- 摸牌阶段，你可以少摸任意张牌并获得等量名其他角色各一张手牌；然后你可以
-- 展示获得的牌，本回合这些牌只能当【杀】使用或打出。
-- 少摸数与实际选择的其他角色数相同。展示后以公共 only-as 机制的 tuxi 来源
-- 限定这批实体牌（cards 集合 / duration = turn）：直接使用/打出被禁止，仅开放
-- 【杀】的使用与打出用途；其他来源的转化权限不因此失效。来源不绑定技能，
-- 失去突袭不撤销效果；每张牌离开手牌区时单独失效。
--
-- 转换入口与卡面提示由独立状态骨架 ziqiao__wei_tuxi_state 提供（复用双刃的
-- 接线方式）：失去突袭后仍可把这批牌当【杀】使用或打出；骨架只给本次获得的
-- 实体牌加提示，且只通知持有者，回合结束/离手时清理。
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local Invoke = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.invoke_targets"
local OnlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local Prey = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.prey"

local STATE = "ziqiao__wei_tuxi_state"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_wei004_1",
}
skill.ziqiaoImplemented = true

-- 从每张牌实际入手的事件开始检查，展示前后离手再返回均不恢复。
local function retainedCards(player, ids, acquiredAt)
  local hand, logic = player:getCardIds("h"), player.room.logic
  return table.filter(ids, function(id)
    if not table.contains(hand, id) then return false end
    local left = logic:getEventsByRule(GameEvent.MoveCards, 1, function(e)
      if e.interrupted then return false end
      return table.find(e.data, function(move)
        return move.from == player and (move.to ~= player or move.toArea ~= Card.PlayerHand)
          and table.find(move.moveInfo, function(info)
            return info.cardId == id and info.fromArea == Card.PlayerHand
          end)
      end)
    end, acquiredAt[id])
    return #left == 0
  end)
end

local function handTargets(player)
  local room = player.room
  return table.filter(room:getOtherPlayers(player, false), function(p)
    return p:isAlive() and not p:isRemoved() and not p:isKongcheng()
  end)
end

skill:addEffect(fk.DrawNCards, {
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    return target == player and player:hasSkill(skill.name)
      and data.n > 0 and #handTargets(player) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local targets = handTargets(player)
    local max = math.min(data.n, #targets)
    if max < 1 then return false end
    local tos = Invoke.ask(room, player, {
      targets = targets,
      min_num = 1,
      max_num = max,
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei004_1-choose:::" .. max,
      invoke_prompt = "#ziqiao__skill_wei004_1-invoke:::" .. data.n,
    })
    if #tos == 0 then return false end
    -- 确认目标即支付少摸的消耗，取牌期间的结算应读到扣减后的数值。
    DrawCount.set(player, data, skill.name, data.n - #tos)
    room:sortByAction(tos)
    event:setCostData(self, { tos = tos })
    return true
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local tos = event:getCostData(self).tos
    local obtained, acquiredAt = {}, {}
    for _, to in ipairs(tos) do
      if player.dead then break end
      if to.dead or to:isRemoved() or to:isKongcheng() then
        -- 目标中途无手牌时不再获得；少摸数仍按已选择的目标数结算。
      else
        local cid = room:askToChooseCard(player, {
          target = to,
          flag = "h",
          skill_name = skill.name,
          prompt = "#ziqiao__skill_wei004_1-take:" .. to.id,
        })
        if cid ~= nil and cid ~= -1 and table.contains(to:getCardIds(Player.Hand), cid) then
          local ids, eventId = Prey.obtain(room, player, cid, skill.name)
          for _, id in ipairs(ids) do
            table.insertIfNeed(obtained, id)
            acquiredAt[id] = eventId
          end
        end
      end
    end
    obtained = retainedCards(player, obtained, acquiredAt)
    if #obtained == 0 or player.dead then return end
    if not room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_wei004_1-reveal",
    }) then
      return
    end
    room:showCards(obtained, player)
    obtained = retainedCards(player, obtained, acquiredAt)
    if #obtained == 0 or player.dead then return end
    for _, id in ipairs(obtained) do
      OnlyAs.addSource(room, {
        def = "tuxi", holder = player, cards = { id }, duration = "turn", reason = skill.name,
        direct_zones = { "hand" }, view_zones = { "hand" },
      })
    end
    -- 独立回合状态提供转换入口与本次获得的牌的卡面提示；不绑定突袭本体，
    -- 因此失去突袭后仍可当【杀】使用或打出。
    room:handleAddLoseSkills(player, STATE, STATE, false, true)
    local state = Fk.skill_skels[STATE]
    if state ~= nil and type(state.stampCards) == "function" then
      state.stampCards(room, player, obtained)
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_wei004_1-invoke"] = "突袭：你可以少摸至多 %arg 张牌并获得等量名其他角色各一张手牌",
  ["#ziqiao__skill_wei004_1-choose"] = "突袭：选择至多 %arg 名其他角色",
  ["#ziqiao__skill_wei004_1-take"] = "突袭：获得 %src 的一张手牌",
  ["#ziqiao__skill_wei004_1-reveal"] = "突袭：你可以展示获得的牌，本回合这些牌只能当【杀】使用或打出",
}

return skill
