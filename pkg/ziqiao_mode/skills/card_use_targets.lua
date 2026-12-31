local Modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.modes"
local ExtraTargets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.extra_targets"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

-- HanJin room rule for the public use-target strategy:
--   * a FilterSkill supplies a policy-aware CardSkill proxy to UI/server target
--     selection;
--   * a TargetModSkill implements "no distance limit" without touching other
--     printed conditions;
--   * PreCardUse revalidates only uses carrying a server-issued strategy token,
--     so forged extra_data cannot bypass the target rule.
local skill = fk.CreateSkill {
  name = C.RULE_SKILL,
  tags = { Skill.Compulsory },
}

local function inZiqiao(player)
  return player ~= nil and player.room ~= nil
    and Modes.inRoom(player.room)
end

skill:addEffect("filter", {
  card_skill_filter = function(self, card, player)
    if card == nil or card.skill == nil or player == nil then return nil end
    if C.activePolicy(Fk:currentRoom(), player, card) == nil then return nil end
    return C.proxyNameFor(card.skill)
  end,
})

skill:addEffect("targetmod", {
  bypass_distances = function(self, player, card_skill, card, to)
    if card == nil then return false end
    local rec = C.activePolicy(Fk:currentRoom(), player, card)
    return rec ~= nil and rec.kind == C.KIND_BYPASS_DISTANCE
  end,
})

-- Keep the publicly declared individual targets before other skills can replace
-- or append them. A group representative chooses a side, not each member.
skill:addEffect(fk.AfterCardUseDeclared, {
  global = true,
  can_refresh = function(self, event, target, player, use)
    return target == player and inZiqiao(player) and player == player.room.current and player.phase == Player.Play
      and use.card.type == Card.TypeTrick and not use.toCard and not use.responseToEvent
      and use.tos and #use.tos > 0
  end,
  on_refresh = function(self, event, target, player, use)
    local extra = use.extra_data or {}
    if extra.ziqiao_extra_target_context or extra.fix_targets or extra.must_targets
      or (extra.ziqiao_use_targets or {}).kind == C.KIND_EXPLICIT
      or use.card:getFixedTargets(player, extra) then return end
    for _, recipient in ipairs(use.tos) do ExtraTargets.recordTrickChoice(use, recipient) end
  end,
})

skill:addEffect(fk.PreCardUse, {
  global = true,
  mute = true,
  is_delay_effect = true,
  priority = 30,
  can_trigger = function(self, event, target, player, data)
    return target == player and inZiqiao(player) and data ~= nil and data.card ~= nil
      and data.extra_data ~= nil
      and (data.extra_data.ziqiao_use_targets ~= nil
        or data.extra_data.ziqiao_use_targets_token ~= nil)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local rec = C.trustedPolicy(room, data)
    if rec == nil then
      C.releaseToken(room, data)
      return true
    end
    -- Declared stage: card.skill:onUse already ran, so group/AOE expansion and
    -- 借刀 main/sub transformation must be accepted while the original
    -- selection and every added/sub target are still rechecked.
    if not C.validateUse(room, player, data, rec, nil,
      { require_trusted = true, stage = "declared" }) then
      C.releaseToken(room, data)
      return true
    end
  end,
})

skill:addEffect(fk.CardUseFinished, {
  global = true,
  mute = true,
  priority = -100,
  can_refresh = function(self, event, target, player, data)
    return target == player and data ~= nil
  end,
  on_refresh = function(self, event, target, player, data)
    C.releaseToken(player.room, data)
  end,
})

skill:addEffect(fk.GameStart, {
  global = true,
  mute = true,
  can_refresh = function(self, event, target, player)
    return player.seat == 1 and inZiqiao(player)
  end,
  on_refresh = function(self, event, target, player)
    C.clearTokens(player.room)
  end,
})

skill:addEffect(fk.TurnStart, {
  global = true,
  mute = true,
  priority = -100,
  can_refresh = function(self, event, target, player)
    return target == player and inZiqiao(player)
  end,
  on_refresh = function(self, event, target, player)
    -- A use aborted by another PreCardUse skill may skip both this rule's
    -- cleanup and CardUseFinished; a new turn cannot carry an old one-use token.
    C.clearTokens(player.room)
  end,
})

Fk:loadTranslationTable {
  [C.RULE_SKILL] = "汉晋用牌目标规则",
}

return skill
