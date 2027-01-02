local Declarations = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.declarations"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local GeneralRequests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_requests"
local Skills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skills"
local ViewAs = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.view_as"
local Salvation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.salvation"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Deadline = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.deadline"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local Reactions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_reactions"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Expansion = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.expansion"
local Cuipo = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.cuipo"
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local Slash = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_supply"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local VirtualAttack = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.virtual_attack"
local Transfer = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.transfer"
local EffectChoice = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.effect_choice"
local GeneralValue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_value"
local Nu = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nu"
local BuchenResponse = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen_response"
local Commander = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.commander"
local LimitedTrigger = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.limited_trigger"
local HegemonyMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hegemony_marks"
local Hidden = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hidden_targets"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local LordFlags = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.lord_flags"
local AttackProtection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.attack_protection"
local EarlyReveal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.early_reveal"
local SpPlay = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_play"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local Heg = require "packages.hegemony.util"

local Shilu = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.shilu"
local Robot = SmartAI:subclass("HanjinRobot")

local knownKingdom = Diplomacy.knownKingdom

function Robot:isFriend(target)
  if not target or target.dead or target:isRemoved() then return false end
  if target == self.player then return true end
  local own, theirs = Diplomacy.publicFaction(self.player), Diplomacy.publicFaction(target)
  return type(own) == "string" and own == theirs and Heg.compareKingdomWith(self.player, target)
end

function Robot:isEnemy(target)
  if not target or target == self.player or target.dead or target:isRemoved()
    or not knownKingdom(target.kingdom) then return false end
  local own, theirs = Diplomacy.publicFaction(self.player), Diplomacy.publicFaction(target)
  if own then
    return own == self.player or theirs == target or Heg.compareKingdomWith(self.player, target, true)
  end
  -- A robot knows its own selection. Its eventual reveal can also make it wild,
  -- so a matching unrevealed faction does not prove an alliance.
  local kingdom = self.player:getMark("__heg_kingdom")
  return knownKingdom(kingdom) and (kingdom == "wild" or kingdom ~= target.kingdom)
end

function Robot:attitude(target)
  return Diplomacy.attitude(self, target)
end

function Robot:hostileScore(target, tactical)
  return Diplomacy.hostileScore(self, target, tactical)
end

function Robot:supportScore(target, tactical)
  return Diplomacy.supportScore(self, target, tactical)
end

function Robot:makeReply()
  local room = self.room
  local handler, currentSelf = room.current_request_handler, Self
  local skill = self.command == "AskForUseActiveSkill" and Fk.skills[self.data[1]]
  local extra = skill and skill._extra_data
  local previousDianhou = Dianhou.swapRobotRequest(self.player, function() return self.handler end)
  local ok, reply, timedOut = Deadline.run(SmartAI.makeReply, self)
  Dianhou.swapRobotRequest(self.player, previousDianhou)
  if ok and not timedOut then return reply end

  -- A deadline can unwind the native request setup before its cleanup.
  self.handler = nil
  self.mem = nil
  room.current_request_handler = handler
  Self = currentSelf
  if skill then skill._extra_data = extra end
  if timedOut then
    fk.qWarning(string.format("HanJin AI skipped %s for seat %d after 10 seconds", self.command, self.player.seat))
    return "__cancel"
  end
  error(reply, 0)
end

local function choosePlay(self)
  local controller = LimitedTrigger.controlledBy(self.player)
  if controller then
    local reply = LimitedTrigger.controlledPlay(self, controller)
    if reply ~= nil then return reply end
  end
  local p = self.player
  local reveal = EarlyReveal.play(self)
  if reveal then return reveal end
  if p:getHandcardNum() == p.maxHp + 1 and p:usedCardTimes("slash", Player.HistoryPhase) == 0
    and table.find(self.room:getOtherPlayers(p), function(to)
      local name = "ziqiao__skill_han061_1"
      return self:isEnemy(to) and to:hasShownSkill(name) and Cost.effectable(to, name)
        and to:usedSkillTimes(name, Player.HistoryTurn) == 0
    end) then
    local attack = Cards.play(self, "damage", nil, "ziqiao__slash")
    if attack then return attack end
  end
  local guanchao = Cards.guanchao(self)
  if guanchao then return guanchao end
  if Cost.effectable(self.player, "ziqiao__skill_han014_1") then
    local index = Cuipo.useIndex(self.player, self.room.logic:getCurrentEvent())
    for _, stage in ipairs(Personality.standardOrder) do
      local reply = Cards.play(self, stage, index) or ViewAs.play(self, stage, index)
      if reply then return reply end
    end
  end
  local checkedSalvation = false
  for _, stage in ipairs(Personality.playOrder(self)) do
    local reply
    if not checkedSalvation and (stage == "support" or stage == "damage") then
      checkedSalvation = true
      reply = Salvation.play(self)
      if reply then return reply end
    end
    if stage == "cheap_recast" then
      reply = Cards.recast(self, true)
    else
      if stage == "damage" then
        local hasDianhou = self.player:getMark(Dianhou.mark) > 0
        reply = Skills.play(self, "attack_prep") or AttackProtection.prepare(self)
          or (hasDianhou and (ViewAs.wine(self) or Cards.play(self, stage, nil, "ziqiao__analeptic")
            or ViewAs.dianhou(self, "slash", true)))
          or ViewAs.fiveElements(self) or (not hasDianhou and ViewAs.wine(self))
          or AttackProtection.multiTarget(self)
      end
      reply = reply or Cards.play(self, stage) or (stage == "support" and Cards.placeBreastplate(self))
        or Skills.play(self, stage) or ViewAs.play(self, stage)
      if stage == "damage" and type(reply) == "table" and type(reply.card) == "number"
        and #(reply.targets or {}) <= 1
        and Fk:getCardById(reply.card).trueName == "slash"
        and table.contains(self:getEnabledSkills(), "ziqiao_commander_ability") then
        self:unSelectAll()
        reply = Commander.use(self, stage, nil, Cards.bestPhysicalSlashValue(self)) or reply
      elseif not reply then
        reply = Commander.use(self, stage)
      end
    end
    if reply then return reply end
    if stage == "draw" then
      reply = Skills.cooperativeAlliance(self)
      if reply then return reply end
    end
  end
  return self.mem.paidEquipment or Cards.recast(self) or Skills.play(self, "recast") or Skills.play(self, "last")
    or Skills.fallbackAlliance(self) or Cards.threatenEmperor(self) or ViewAs.play(self, "last")
    or AttackProtection.pressure(self)
end

-- 单次决策超时拦不住快速重询。仅在同一出牌阶段、同一可见局面下，
-- 同一个回包第三次出现才结束出牌。交替重复的两种操作也分别计数。
local function playKey(ai, reply)
  local hand = ai.player:getCardIds("h")
  table.sort(hand)
  local state = {hand, reply.card, reply.targets or {}, reply.interaction_data or false}
  for _, p in ipairs(ai.room.players) do
    table.insert(state, {p.id, p.dead, p:isRemoved(), p.hp, p.maxHp, p.shield, p.chained,
      p.faceup, p.kingdom, p.general, p.deputyGeneral, p:getHandcardNum(), p:getCardIds("ej")})
  end
  return json.encode(state)
end

function Robot:handlePlayCard()
  local reply = choosePlay(self)
  if type(reply) ~= "table" or not reply.card then return reply end
  local event = self.room.logic:getCurrentEvent()
  local phase = event and event:findParent(GameEvent.Phase, true)
  if not phase or phase.data.phase ~= Player.Play or phase.data.who ~= self.player then return reply end
  if self.playPhaseId ~= phase.id then
    self.playPhaseId, self.playAttempts = phase.id, {}
  end
  local key = playKey(self, reply)
  local count = (self.playAttempts[key] or 0) + 1
  self.playAttempts[key] = count
  if count >= 3 then return "" end
  return reply
end

function Robot:handleAskForSkillInvoke(data)
  local invoke = Commander.chuanxinInvoke(self, data)
  if invoke == nil then invoke = HegemonyMarks.invoke(self, (data[2] or ""):split(":")[1]) end
  if invoke == nil then invoke = Skills.invoke(self, data) end
  if invoke ~= nil then return invoke and "1" or "" end
  return SmartAI.handleAskForSkillInvoke(self, data)
end

function Robot:handleAskForUseActiveSkill(data)
  local reply = Transfer.active(self, data)
  if reply == nil then reply = EffectChoice.targetReply(self, data) end
  if reply == nil then reply = Skills.active(self, data) end
  if reply == nil then reply = VirtualAttack.reply(self, data) end
  if reply ~= nil then return reply end
  return SmartAI.handleAskForUseActiveSkill(self, data)
end

function Robot:handleAskForChoices(data)
  local reply = Commander.costChoice(self, data) or Commander.chuanxinChoice(self, data) or Skills.choice(self, data)
  local frame = Selection.currentCost(self.player)
  local skill = Fk.skills[data[5]]
  if reply and reply[1] and reply[1] ~= "Cancel" and frame
    and skill and skill:getSkeleton() == frame.skill:getSkeleton() then
    Selection.confirm(self.room, self.player)
  end
  return reply
end

function Robot:handleAskForGeneral(data)
  if data[6] == "#ziqiao_shilu-remove" then return { Shilu.remove(self, data[1]) } end
  return Commander.retinueChoice(self, data)
end

function Robot:handleAskForOptions(data)
  return self:handleAskForChoices(data)
end

function Robot:doOKButton()
  if self.command == "AskForUseCard" and self.data[2] == "nullification" and not self:getSelectedSkill() then
    local card = self:getSelectedCard()
    if card and self:okButtonEnabled() then return { card = card.id, targets = {} } end
  end
  return SmartAI.doOKButton(self)
end

function Robot:handleAskForUseCard(data)
  local heji = Declarations.heji(self, data)
  if heji ~= nil then return heji end
  if data[1] == "ziqiao__skill_shuqun038_1" and (data[3] or ""):startsWith("#ziqiao_duyun-use") then
    return Cards.play(self) or ViewAs.play(self, "damage") or ViewAs.play(self, "disrupt") or Commander.use(self) or ""
  end
  if data[3] == "#ziqiao__skill_wu020_1-equip" then
    local id = Cards.yichengEquip(self)
    if id and table.contains(self:getEnabledCards(), id) then
      self:selectCard(id, true)
      if self:okButtonEnabled() then return { card = id, targets = {} } end
    end
    return ""
  end
  if data[1] == "ziqiao__retinue_skill_niujin" or data[1] == "ziqiao__skill_jin016_2"
    or data[1] == "ziqiao__skill_shu023_1" then return Cards.play(self) or Commander.use(self) end
  if data[1] == "ziqiao__skill_jin004_2" and data[3] == "#ziqiao__skill_jin004_2-use" then
    return Cards.retaliate(self, Skills.retaliationTarget(self))
  end
  if data[2] == "slash" then
    if data[1] == "ziqiao__skill_shuhan077_1" then return ViewAs.juyi(self) or "" end
    return ViewAs.bottom(self, "slash") or ViewAs.dianhou(self, "slash", true) or ViewAs.fiveElements(self) or Cards.playEnemySlash(self) or ViewAs.slash(self)
      or BuchenResponse.aocai(self) or Commander.use(self, "damage")
  end
  if data[2] == "jink" then
    local reply = ViewAs.response(self, "jink")
    local effect = Damage.effect(self, self.player)
    if effect and effect.card and effect.card.trueName == "slash"
      and Damage.acceptIncoming(self, effect, Reactions.responseCost(self, reply, "jink")) then return "" end
    reply = reply or BuchenResponse.aocai(self)
    if reply then return reply end
    if effect and effect.card and effect.card.trueName == "slash" then
      local outcome = Damage.incoming(self, effect, self.player)
      return Commander.use(self, nil, -Damage.positionValue(self, outcome))
    end
    return ""
  end
  if data[2] == "nullification" then
    local reply, threat, national = ViewAs.nullification(self, Damage.effect(self))
    if reply ~= "" then return reply end
    return threat and Commander.use(self, nil, threat, nil, national) or ""
  end
  if data[2] == "peach" or data[2] == "peach,analeptic" then
    local reply, selfRescue = ViewAs.rescue(self, data)
    if reply == "" and selfRescue then return Commander.use(self, nil, selfRescue) or "" end
    if reply ~= nil then return reply end
  end
  local reply = SmartAI.handleAskForUseCard(self, data)
  if type(reply) == "table" then return reply end
  if table.contains(self:getEnabledSkills(), "ziqiao_commander_ability") then
    self:unSelectAll()
    return Commander.use(self) or reply
  end
  return reply
end

function Robot:handleAskForResponseCard(data)
  local helper = (data[3] or ""):match("^#ziqiao__skill_qun089_1%-jink:([%-0-9]+)")
  if helper then
    local target = self.room:getPlayerById(tonumber(helper))
    if not self:isFriend(target) then return "" end
    local effect = Damage.effect(self, target)
    if effect and Damage.positionValue(self, (Damage.incoming(self, effect, target))) >= 0 then return "" end
    return ViewAs.response(self, "jink") or ""
  end
  if data[1] == "ziqiao__xuehai_mowangzun_skill" and data[3]
    and data[3]:startsWith("#ziqiao__xuehai-ask:") then return ViewAs.cupResponse(self, data) end
  if data[2] == "slash" or data[2] == "jink" then
    local reply = ViewAs.response(self, data[2])
    local effect = Damage.effect(self)
    if data[2] == "slash" and effect and effect.card and effect.card.trueName == "duel"
      and type(reply) == "table" and type(reply.card) == "number"
      and not Damage.shouldAnswerDuel(self, effect) then return "" end
    local expected = data[2] == "slash" and "savage_assault" or "archery_attack"
    if effect and effect.to ~= self.player then effect = nil end
    if effect and effect.card and effect.card.trueName == expected
      and Damage.acceptIncoming(self, effect, Reactions.responseCost(self, reply, data[2])) then return "" end
    return reply or BuchenResponse.aocai(self)
  end
  return SmartAI.handleAskForResponseCard(self, data)
end

local MiaoxianPanels = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.miaoxian_panels"
function Robot:handleAskForCardsAndChoice(data)
  return MiaoxianPanels.panel(self, data) or GeneralRequests.panel(self, data) or BuchenResponse.cardsAndChoice(self, data) or LordFlags.cardsAndChoice(self, data)
end

function Robot:handleCustomDialog(data)
  local component = data.component
  if component and component.url == "packages/ziqiao_hanjin/pkg/ziqiao_miaoxian/YingyanGuess.qml" then
    return MiaoxianPanels.guess(self, component.prop)
  end
  if Hidden.observe(self, component) then return "OK" end
  local replacement = GeneralRequests.dialog(self, component) or Shilu.deputy(self, component)
    or GeneralValue.changeReply(self, component)
  if replacement ~= nil then return replacement end
  local pair = SpPlay.generalPair(component)
  local prop = component and component.model and component.model.prop
  if prop and prop.ruleType == "ziqiao_heg_pair" and prop.extraData.skillChoices then
    return GeneralValue.landlordReply(self, prop, pair)
  end
  if pair then return pair end
  if component and component.url == "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZhoujunValueBox.qml" then
    if component.prop.prompt == "#ziqiao__skill_wu019_1-alloc" then return Expansion.jueyanAllocation(self, component.prop) end
    return Slash.sealOption(self, component.prop, Cards.safeDamage)
  end
  if component and component.url == "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/GuzhengGainBox.qml" then
    local cards = table.simpleClone(component.prop.cards)
    table.sort(cards, function(a, b)
      local va, vb = Cost.value(self, a), Cost.value(self, b)
      return va == vb and a < b or va > vb
    end)
    return table.slice(cards, 1, component.prop.maxGain + 1)
  end
  return Expansion.damageDialog(self, component) or Nu.dialog(self, component)
end

function Robot:handleAskForArrangeCards(data)
  return Skills.arrange(self, data)
end

function Robot:handleAskForAG(data)
  if data[3] ~= "amazing_grace_skill" then return end
  return Requests.bestCard(data[1], function(id) return Cost.value(self, id) end)
end

function Robot:handleAskForMoveCardInBoard(data)
  return Board.chooseNativeMove(self, data)
end

local function boardCards(ai, prompt, groups, mandatory)
  local fields = (prompt or ""):split(":")
  if fields[1] ~= "#ziqiao_move_board_pick" then return end
  local first, second = tonumber(fields[2]), tonumber(fields[3])
  if first and second then
    return Board.chooseCard(ai, groups, ai.room:getPlayerById(first), ai.room:getPlayerById(second), mandatory)
  end
  return Board.chooseCard(ai, groups, nil, nil, mandatory)
end

function Robot:handleAskForPoxi(data)
  local miaoxian = MiaoxianPanels.poxi(self, data)
  if miaoxian then return miaoxian end
  if data.type == "ziqiao_jianshu" then return Skills.poxi(self, data) end
  if data.type ~= "AskForCardsChosen" or not data.extra_data then return end
  local pack = Skills.poxi(self, data)
  if pack then return pack end
  local prompt = data.extra_data.prompt
  local card = boardCards(self, prompt, data.data, data.cancelable == false)
  if card then return card end
  if prompt == "#ziqiao__sihai_liuqian-choose" then
    local target = self.room:getPlayerById(data.extra_data.to)
    return Removal.lootPair(self, target, { card_data = data.data, visible_data = data.extra_data.visible_data })
  end
  if prompt == "#ziqiao__skill_wu006_1-judge_card" then return Removal.chooseJudge(self, data.data) end
  if prompt == "#ziqiao__skill_jin008_1-give" or prompt == "#ziqiao__skill_jin008_1-gain" then
    local best, value
    local direction = prompt:endsWith("-gain") and 1 or -1
    for _, group in ipairs(data.data or {}) do
      for _, id in ipairs(group[2]) do
        local score = direction * Cost.value(self, id)
        if not value or score > value or (score == value and id < best) then best, value = id, score end
      end
    end
    if best then return { best } end
  end
end

function Robot:handleAskForCardChosen(data)
  local area = data[2]
  if type(area) == "table" and area.card_data then
    local chosen = boardCards(self, data[3], area.card_data, true)
    if chosen and chosen[1] then return chosen[1] end
  end
  local card = Skills.chosen(self, data)
  if card then return card end
  -- Object-form requests are allowed to omit the prompt in FreeKill.
  if data[3] then return SmartAI.handleAskForCardChosen(self, data) end
end

local M = {}

function M.install(room)
  HegemonyMarks.install(room)
  Hidden.install(room)
  for _, player in ipairs(room.players) do
    player.ai = Robot:new(player)
    player.ai.room = room
  end
  local rollNamePrefix = Personality.assign(room)
  local names = {}
  for _, player in ipairs(room.players) do
    -- A seat's owner determines its name, even if someone else controls it later.
    player.ziqiaoRobotSeat = player._splayer:getState() == fk.Player_Robot
    if player.ziqiaoRobotSeat then
      names[tostring(player.id)] = Personality.robotName(player.ai.personalityAxes, rollNamePrefix)
    end
  end
  room:setBanner(Personality.nameBanner, names)
end

return M
