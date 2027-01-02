local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_simayi"
local Targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Battle = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.battle_royal"
local OnlyAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local skill = fk.CreateSkill { name = S.bottom }
skill.ziqiaoImplemented = true

local function available(p)
  return p:hasShownSkill(skill.name) and p:getMark(S.used) < S.limit(p)
end

-- 仅为本次可见的底牌查询鏖战用途，不将牌堆加入手牌区或开放纯打出。
local function battleActions(p, id)
  local room = Fk:currentRoom()
  local request = OnlyAs.currentRequest(room)
  return OnlyAs.actionsForCard(room, p, id, "use", {
    definition = Battle.SOURCE_DEF, authorized = true, check_legal = true,
    extra_data = request and request.extra_data or OnlyAs.clientExtraData(),
  })
end

local function bottomCard(self, p, id)
  if not available(p) or not table.contains(S.window(Fk:currentRoom(), p), id) then return end
  local card = Fk:getCardById(id)
  if card.trueName ~= "peach" then return card end
  local actions = battleActions(p, id)
  if #actions == 0 then return card end
  local choice = self.interaction.data
  for _, action in ipairs(actions) do
    if action.target == choice or (choice == nil and #actions == 1) then
      return OnlyAs.buildCard(p, id, action.target, Battle.SKILL)
    end
  end
end

skill:addEffect("viewas", {
  card_num = 1,
  pattern = ".", expand_pile = function(self, p) return S.window(Fk:currentRoom(), p) end,
  enabled_at_play = function(self, p) return available(p) end,
  enabled_at_response = function(self, p, response) return not response and available(p) end,
  interaction = function(self, p)
    for _, id in ipairs(S.window(Fk:currentRoom(), p)) do
      if Fk:getCardById(id).trueName == "peach" then
        local actions = battleActions(p, id)
        if #actions > 1 then
          local choices = table.map(actions, function(action) return action.target end)
          return UI.ComboBox { choices = choices, default = choices[1] }
        end
      end
    end
  end,
  card_filter = function(self, p, id, selected)
    if #selected > 0 then return false end
    local card = bottomCard(self, p, id)
    -- A local game may also have a ClientInstance without a pending UI
    -- request. Supply the server's current use parameters for robot selection.
    local room = Fk:currentRoom()
    local request = OnlyAs.currentRequest(room)
    local extra = OnlyAs.isServer(room) and (request and request.extra_data or {}) or OnlyAs.clientExtraData()
    return card ~= nil and p:canUseOrResponseInCurrent(card, extra)
  end,
  view_as = function(self, p, cards)
    if #cards == 1 then return bottomCard(self, p, cards[1]) end
  end,
  on_use = function(self, room, effect, card, params)
    local p = effect.from
    local id = card and card:getEffectiveId()
    if not id or not available(p) or not table.contains(S.window(room, p), id)
      or p:prohibitUse(card) or (params and params.is_response) then return skill.name end
    if not params and (room.current ~= p or p.phase ~= Player.Play) then return skill.name end
    local extra = params and params.extra_data or {}
    if params and params.pattern and not card:matchVSPattern(params.pattern) then return skill.name end
    if card.is_passive then
      if not params or not params.pattern or extra.not_passive or #effect.tos > 0 then return skill.name end
    elseif not card:getSkill(p):canUse(p, card, extra) then return skill.name end
    local use = {from = p, card = card, tos = effect.tos, extra_data = table.simpleClone(extra)}
    if card:isVirtual() then
      local context = { mode = "use", pattern = params and params.pattern, extra_data = extra,
        definition = Battle.SOURCE_DEF }
      OnlyAs.authorizeCard(room, p, id, skill.name, context)
      if not OnlyAs.validateUse(room, p, use, context) then
        OnlyAs.clearAuthorization(room, p)
        return skill.name
      end
    elseif not Targets.validateTargets(room, p, use, nil, "selection") then return skill.name end
    use.extra_data.ziqiao_zanshi = true
    return use
  end,
})
skill:addEffect(fk.AfterCardUseDeclared, {
  global = true,
  can_refresh = function(self, event, target, player, data)
    return target == player and data.extra_data and data.extra_data.ziqiao_zanshi
  end,
  on_refresh = function(self, event, target, p) p.room:addPlayerMark(p, S.used) end,
})
for _, timing in ipairs({ fk.AfterCardsMove, fk.AfterDrawPileShuffle, fk.GeneralShown, fk.GeneralHidden,
  fk.EventAcquireSkill, fk.EventLoseSkill, fk.Death, fk.GameStart }) do
  skill:addEffect(timing, {
    global = true,
    can_refresh = function(self, event, target, p)
      return p:hasShownSkill(skill.name) or p.tag.ziqiao_zanshi_view ~= nil
    end,
    on_refresh = function(self, event, target, p) S.refresh(p.room, p) end,
  })
end
Fk:addQmlMark {
  name = "ziqiao_zanshi", how_to_show = function(_, value) return type(value) == "table" and tostring(#value) or "" end,
  qml = function(_, value)
    if type(value) == "table" then
      return { url = "packages/ziqiao_hanjin/pkg/ziqiao_bingqing/qml/ZanshiPile.qml", prop = { ids = value } }
    end
  end,
}
Fk:loadTranslationTable { [S.view] = "攒势", ziqiao_zanshi_bottom = "攒势", ziqiao_zanshi = "攒势" }
return skill
