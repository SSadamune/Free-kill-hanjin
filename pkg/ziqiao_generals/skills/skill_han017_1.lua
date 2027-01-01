-- HAN017 刘繇 · 戡难
--
-- 规则基线：docs/rules/generals/han017-liuyao.md 与
-- rulebook/terms/description-terms/and.md。
-- 出牌阶段每名角色限一次：与一名角色拼点；赢的角色“可以获得没赢的拼点牌
-- 并令你本回合使用下张【杀】伤害+1”。按“并”的语义，只有实际取得没赢的
-- 拼点牌时，才同时建立下张【杀】的 +1；不能取得时不得单独加伤。
-- 若刘繇赢，本回合不能再发动。限次与锁定标记在发动者身上并按 Exchange
-- 技能前缀命名；拼点后续与下张【杀】加值都由房间级延迟监听处理，不依赖
-- 当前是否仍有戡难。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_han017_1",
}

local USED_TARGETS = "ziqiao__skill_han017_1-given_targets-phase"
local LOCK = "ziqiao__skill_han017_1-locked-turn"
local NEXT_SLASH = "@[ziqiao_kannan_damage]-turn"
local DELAY_SKILL_NAME = "#ziqiao_skill_han017_1_delay"
local OPTION_TAKE = "#ziqiao__skill_han017_1-take"
local OPTION_DECLINE = "#ziqiao__skill_han017_1-decline"

local delay_skill

local function currentRoom(player)
  return Fk:currentRoom()
end

local function usedTargets(player)
  return player:getTableMark(USED_TARGETS)
end

local function eligibleTargets(player)
  local room = currentRoom(player)
  if room == nil then return {} end
  local used = usedTargets(player)
  local ret = {}
  for _, p in ipairs(room:getPresentPlayers()) do
    if p ~= player and p:isAlive() and not p:isRemoved()
      and not table.contains(used, p.id) and player:canPindian(p) then
      table.insert(ret, p)
    end
  end
  return ret
end

local function pindianOutcome(data)
  if data.reason ~= skill.name or #data.tos ~= 1 then return end
  local result = data.results[data.tos[1]]
  if result == nil or result.winner == nil then return end
  local losingCard = result.winner == data.from and result.toCard or data.fromCard
  return result.winner, losingCard and losingCard:getEffectiveId()
end

--- 房间级延迟监听器：模块缓存保证同名技能对象唯一；不检查刘繇当前是否仍
--- 有技能，已建立的拼点后续与下张【杀】加值不因失技/暗置/交换消失。
---@param room Room
local function ensureDelaySkill(room)
  if room == nil then return end
  if delay_skill == nil then delay_skill = Fk.skills[DELAY_SKILL_NAME] end
  if delay_skill == nil then
    local skel = fk.CreateSkill { name = DELAY_SKILL_NAME }
    skel:addEffect(fk.PindianFinished, {
      global = true,
      is_delay_effect = true,
      can_refresh = function(self, event, target, player, data)
        return player == data.from and pindianOutcome(data) == player
      end,
      on_refresh = function(self, event, target, player)
        player.room:addPlayerMark(player, LOCK, 1)
      end,
      can_trigger = function(self, event, target, player, data)
        local winner, cid = pindianOutcome(data)
        return winner == player and not player.dead and not player:isRemoved()
          and cid ~= nil and player.room:getCardArea(cid) == Card.Processing
      end,
      on_trigger = function(self, event, target, player, data)
        local room = player.room
        local _, cid = pindianOutcome(data)
        local choice = room:askToChoice(player, {
          choices = { OPTION_TAKE, OPTION_DECLINE },
          skill_name = skill.name,
          prompt = "#ziqiao__skill_han017_1-take",
          cancelable = false,
        })
        if choice ~= OPTION_TAKE or room:getCardArea(cid) ~= Card.Processing then return end
        room:obtainCard(player, cid, true, fk.ReasonPindian, player, skill.name)
        room:addPlayerMark(data.from, NEXT_SLASH, 1)
      end,
    })
    skel:addEffect(fk.AfterCardUseDeclared, {
      global = true,
      is_delay_effect = true,
      can_refresh = function(self, event, target, player, data)
        return target ~= nil and type(data) == "table"
          and not data.__ziqiao_han017_1_next_done
          and data.card ~= nil and data.card.trueName == "slash"
          and target:getMark(NEXT_SLASH) > 0
      end,
      on_refresh = function(self, event, target, player, data)
        local bonus = target:getMark(NEXT_SLASH)
        if bonus <= 0 then return end
        data.__ziqiao_han017_1_next_done = true
        target.room:setPlayerMark(target, NEXT_SLASH, 0)
        -- 绑定到这一次 UseCardData：同一张杀的多目标/多次伤害共享同一加值，
        -- 不按每个目标或每次伤害分别消费。
        data.additionalDamage = (data.additionalDamage or 0) + bonus
      end,
    })
    delay_skill = skel:createSkill()
    Fk.skills[DELAY_SKILL_NAME] = delay_skill
    for _, effect in ipairs(skel.effects) do Fk.skills[effect.name] = effect end
  end
  if not room:hasSkill(DELAY_SKILL_NAME) then
    room:addSkill(delay_skill)
  end
end

skill:addEffect("active", {
  anim_type = "offensive",
  prompt = "#ziqiao__skill_han017_1-prompt",
  card_filter = Util.FalseFunc,
  target_filter = function(self, player, to_select, selected)
    return #selected == 0 and to_select ~= player
      and to_select:isAlive() and not to_select:isRemoved()
      and not table.contains(usedTargets(player), to_select.id)
      and player:canPindian(to_select)
  end,
  can_use = function(self, player)
    return player:getMark(LOCK) == 0
      and #player:getCardIds(Player.Hand) > 0
      and #eligibleTargets(player) > 0
  end,
  target_num = 1,
  on_use = function(self, room, effect)
    local player = effect.from
    local target = effect.tos and effect.tos[1]
    if player == nil or target == nil or player.dead or target.dead or target:isRemoved() then return end
    if player:getMark(LOCK) > 0 then return end
    if table.contains(usedTargets(player), target.id) then return end
    if not player:canPindian(target) then return end

    ensureDelaySkill(room)
    room:addTableMarkIfNeed(player, USED_TARGETS, target.id)
    player:pindian({ target }, skill.name)
  end,
})

skill:addAcquireEffect(function(self, player)
  ensureDelaySkill(player.room)
end)

Fk:loadTranslationTable {
  ["ziqiao__skill_han017_1"] = "戡难",
  [DELAY_SKILL_NAME] = "戡难：取得拼点牌",
  [":ziqiao__skill_han017_1"] = "出牌阶段每名角色限一次，你可以与一名角色拼点：赢的角色可以获得没赢的拼点牌并令你本回合使用下张【杀】伤害+1，若你赢，你本回合不能再发动此技能。",
  ["#ziqiao__skill_han017_1-prompt"] = "戡难：与一名角色拼点",
  ["#ziqiao__skill_han017_1-take"] = "戡难：是否取得没赢的拼点牌并令其下张【杀】伤害+1",
  [OPTION_TAKE] = "取得拼点牌",
  [OPTION_DECLINE] = "不取得",
  ["ziqiao_kannan_damage"] = "戡难",
  [NEXT_SLASH] = "戡难",
}

Fk:addQmlMark {
  name = "ziqiao_kannan_damage",
  how_to_show = function(_, bonus) return bonus and ("伤害+" .. bonus) or "" end,
}

skill.ziqiaoImplemented = true

return skill
