local GeneralActions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_actions"
local BuchenFollowups = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen_followups"
local Contests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.contests"
local Miaoxian = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.miaoxian"
local Panels = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.miaoxian_panels"
local activeButtons = table.simpleClone(GeneralActions.stages)
for name, stage in pairs(Miaoxian.stages) do activeButtons[name] = stage end
activeButtons.ziqiao__skill_wei020_1 = "draw"
activeButtons.ziqiao__skill_wu038_1 = "recast"
activeButtons.ziqiao__skill_am_wu122_1 = "last"
activeButtons.ziqiao__skill_wujin046_1 = "damage"
for name, stage in pairs(Contests.stages) do activeButtons[name] = stage end
local GeneralRequests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.general_requests"
local BuchenDecisions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen_decisions"
local Declarations = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.declarations"
local Cards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cards"
local Cost = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.costs"
local Diplomacy = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.diplomacy"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage"
local SlashDefense = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.slash_defense"
local Health = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.health_value"
local Income = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.card_income"
local Qianxi = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.qianxi"
local AttackSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.attack_skills"
local Reactions = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.damage_reactions"
local ReactiveReveal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.reactive_reveal"
local Command = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.command"
local Removal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.removal"
local Expansion = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.expansion"
local Sunce = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_sunce"
local Bian = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.bian_common"
local Quan = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.quan_common"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"
local Triggers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.trigger_policies"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"
local EffectChoice = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.effect_choice"
local Play = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.play_policies"
local SkillEffects = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.skill_effects"
local Judgment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.judgment"
local Board = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.board"
local WuPhases = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.wu_phases"
local ShiVector = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.shi_vector"
local Nu = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nu"
local Zongheng = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.zongheng"
local ZonghengTriggers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.zongheng_triggers"
local Buchen = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen"
local BuchenResponse = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen_response"
local BuchenBanner = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.buchen_banner"
local HegemonyMarks = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.hegemony_marks"
local LordFlags = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.lord_flags"
local WonderMap = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.wonder_map"
local Equipment = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.equipment"
local StandardRetinue = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.standard_retinue"
local Cooperation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cooperation"
local Followups = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.cooperation_followups"
local ArraySummon = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.array_summon"
local EarlyReveal = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.early_reveal"
local SameName = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.same_name_skills"
local LimitedPlay = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.limited_play"
local LimitedTrigger = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.limited_trigger"
local RoundSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.round_skills"
local SpPlay = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_play"
local SpRequests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_requests"
local SpTriggers = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.sp_triggers"
local Nullification = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.nullification"
local Unexpectation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.unexpectation"
local AttackProtection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.attack_protection"
local Fudi = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.skills.skill_qun023_2"

local Adaptation = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.adaptation"

local Delayed = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.delayed_tricks"
local Pindian = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.pindian"

local M = {}

local free = {
  ["#ziqiao__skill_han002_1-invoke"] = true, -- 诗怨
  ["#ziqiao__skill_han001_1-invoke"] = true, -- 天命无可弃手牌
  ["#ziqiao__skill_han012_1-black"] = true, -- 铸典亮黑牌后摸牌
  ["#ziqiao__skill_han022_2-invoke"] = true, -- 安境
  ["#ziqiao__skill_jin014_2-invoke"] = true, -- 夺气
  ["#ziqiao__skill_qun003_2-invoke"] = true, -- 闭月
  ["#ziqiao__skill_qun005_1-retrieve"] = true, -- 双雄取牌
  ["#ziqiao__skill_qun081_2-invoke"] = true, -- 杀绝
  ["#ziqiao__skill_shu004_2-invoke"] = true, -- 空城
  ["#ziqiao__skill_shu018b_1-invoke"] = true, -- 生息
  ["#ziqiao__skill_shu021_3-invoke"] = true, -- 存嗣的获得牌部分
  ["#ziqiao__skill_wei007_2-invoke"] = true, -- 洛神
  ["#ziqiao__skill_wei007_2-repeat"] = true,
  ["#ziqiao__skill_wei014_1-invoke"] = true, -- 行殇
  ["#ziqiao__skill_wei032_1-invoke"] = true, -- 精策
  ["#ziqiao__skill_wu008_2-invoke"] = true, -- 枭姬
  ["#ziqiao__skill_wu010_1-invoke"] = true, -- 激昂
  ["#ziqiao__skill_wu010_3-invoke"] = true, -- 魂殇
  ["#ziqiao__skill_wu012_2-invoke"] = true, -- 酣战
  ["#ziqiao__breastplate-invoke"] = true, -- 引擎已限定致命或至少两点伤害
  ["#ziqiao__jinxiu_zhengpao-invoke"] = true,
}

-- Each slot is the index of the affected player in the prompt.
local hostile = {
  ["#ziqiao__skill_wei003_1-invoke"] = 2, -- 刚烈
  ["#ziqiao__wei023-invoke"] = 3, -- 横江
  ["#ziqiao__skill_wu020_2-invoke"] = 2, -- 破军
  ["#ziqiao__dragon_phoenix-slash"] = 3,
  ["#ziqiao__dragon_phoenix-dying"] = 3,
  ["#ziqiao__retinue_skill_baima_yicong-invoke"] = 2,
  ["#ziqiao__retinue_skill_xiliang_jingqi-discard"] = 2,
}

function M.promptTarget(ai, fields, index)
  local id = tonumber(fields[index])
  return id and ai.room:getPlayerById(id)
end

local function parentData(ai, kind)
  local event = ai.room.logic:getCurrentEvent()
  local parent = event and event:findParent(kind, true)
  return parent and parent.data
end

function M.retaliationTarget(ai)
  local use = parentData(ai, GameEvent.UseCard)
  return use and use.from
end

local WildLord = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.wild_lord"

function M.invoke(ai, data)
  local name, prompt = data[1], data[2] or ""
  if name == "ziqiao__skill_em_am_wei002_jin009_3" then return WildLord.zhibian(ai) end
  local fields = prompt:split(":")
  local key, player = fields[1] or "", ai.player
  local cooperative = Cooperation.invoke(ai, key, fields)
  if cooperative == nil then cooperative = Followups.invoke(ai, key, fields) end
  if cooperative ~= nil then return cooperative end
  local flag = LordFlags.invoke(ai, key, M.promptTarget(ai, fields, 3))
  if flag ~= nil then return flag end
  if key == "#ziqiao__skill_shu019_2-invoke" then return Qianxi.invoke(ai) end
  if key == "#ziqiao-jinchong-view" then return true end
  if key == "#ziqiao__skill_wei002_1-invoke" then
    local source = M.promptTarget(ai, fields, 2)
    if not source then return false end
    local _, value = Removal.pick(ai, source, source == player and "e" or "he", true)
    return value ~= nil and value > 0
  end
  local expansion = Expansion.invoke(ai, key, fields)
  if expansion ~= nil then return expansion end
  local retinue = StandardRetinue.invoke(ai, key)
  if retinue ~= nil then return retinue end
  if key == "#ziqiao__skill_wu024_1-invoke" then
    local source, target = M.promptTarget(ai, fields, 2), M.promptTarget(ai, fields, 3)
    return ai:isEnemy(source) and ai:isFriend(target) and target:isWounded()
      and target:getMark("@@command5_effect-turn") == 0
  end
  if key == "#ziqiao__skill_jin021_2-invoke" then
    return RoundSkills.zhuizhu(ai, M.promptTarget(ai, fields, 3), tonumber(fields[4]))
  end
  if key == "#ziqiao__skill_jin021_2-prevent" then
    return ai:isFriend(M.promptTarget(ai, fields, 3))
  end
  if key == "#ziqiao__qun_cards_rule_luanji_draw" then
    return EffectChoice.invoke(ai, { { kind = "draw" } })
  end
  if free[key] or key == "#ziqiao__zhoujun-invoke" then return true end
  if key == "#ziqiao__skill_jin005_2-invoke" then return Triggers.shunliuWorth(ai) end
  if key == "#ziqiao__skill_qun008_2-invoke" then
    local frame = Selection.currentCost(player)
    local aim = frame and frame.data
    return aim ~= nil and aim.card ~= nil and Cards.safeDamage(ai, aim.card, aim.to, aim.use)
      and Removal.pick(ai, aim.to, "e", false) ~= nil
  end
  if hostile[key] then return ai:isEnemy(M.promptTarget(ai, fields, hostile[key])) end
  if key == "#ziqiao__skill_han019_2-invoke" then
    local target = M.promptTarget(ai, fields, 3)
    return ai:isEnemy(target) and target.hp <= 0
  end
  if key == "#ziqiao__skill_wei008_2-invoke" or key == "#ziqiao__retinue_skill_huweijun-invoke" then
    return Board.worthMoving(ai)
  end
  if key == "#ziqiao__skill_wu003_2-invoke" then
    local suits, types = WuPhases.mouduanConditions(player)
    return (suits and types and not player:hasSkill("ziqiao__skill_wu003_3")) or Board.worthMoving(ai)
  end
  if key == "#ziqiao__skill_wei001_1-invoke" then return Income.unknown(ai, player) > 0 end
  if key == "#ziqiao__skill_wei017_2-invoke" then
    return Reactions.wangxiScore(ai, player, M.promptTarget(ai, fields, 3)) > 0
  end
  if key == "#ziqiao__retinue_skill_fuxin_sishi-give-invoke" then
    return ai:isFriend(M.promptTarget(ai, fields, 2))
  end
  local skill = type(name) == "string" and Fk.skills[name]
  local skeleton = skill and skill:getSkeleton()
  local original = skeleton and skeleton.name or name
  if original == "ziqiao__skill_hanwu071_1" then return Pindian.jusang(ai) end
  if original == "ziqiao__zouyu_fan_skill" then return Equipment.fanInvoke(ai, Selection.currentCost(player)) end
  if original == "ziqiao__skill_shujin083_1" and key == "" then return ai:isFriend(ai.room.current) end
  local frame = prompt == "" and Selection.currentCost(player)
  local hidden = skeleton and frame and frame.skill:getSkeleton() == skeleton and player:isFakeSkill(original)
  if hidden and not ReactiveReveal.canReveal(player, Fk.skills[original]) then return false end
  if original == "ziqiao__skill_qunwu254_1" and key == "" then return RoundSkills.raoxi(ai) end
  local request = Miaoxian.invoke(ai, original, key, fields)
  if request == nil then request = BuchenFollowups.invoke(ai, original, key) end
  if request == nil then request = Contests.invoke(ai, key, fields) end
  if request == nil then request = GeneralRequests.invoke(ai, original, key, fields) end
  if request == nil then request = BuchenDecisions.invoke(ai, original) end
  if request ~= nil then return request end
  local sp = SpTriggers.invoke(ai, original, key, fields)
  if sp ~= nil then return sp end
  local limited = LimitedTrigger.invoke(ai, SameName.canonicalHistoryKey(original), key, fields)
  if limited ~= nil then return limited end
  local pack = ShiVector.invoke(ai, original, fields)
  if pack == nil then pack = Nu.invoke(ai, original, fields) end
  if pack == nil then pack = ZonghengTriggers.invoke(ai, original, key, fields) end
  if pack == nil then pack = Buchen.invoke(ai, original, key, fields) end
  if pack ~= nil then return pack end
  local decision = Triggers.invoke(ai, original, fields)
  if decision ~= nil then return decision end
  if original == "ziqiao__eight_diagram_skill" then return true end
  if original == "ziqiao__kylin_bow_skill" then
    local damage = parentData(ai, GameEvent.Damage)
    return damage ~= nil and ai:isEnemy(damage.to)
  end
  if key == "#ziqiao__skill_shu016_2-invoke" then
    local hand = player:getCardIds("h")
    return player.hp == 1 and player:isWounded() and #hand == 1 and Cost.value(ai, hand[1]) <= 3
  end
  if key == "#ziqiao_ice_damage_skill-invoke" then
    local damage = parentData(ai, GameEvent.Damage)
    if not damage or damage.from ~= player or damage.chain or damage.damage <= 0 then return false end
    local target = damage.to
    local discard = Removal.iceValue(ai, target)
    if not discard then return false end
    local effect = damage.card and Damage.effect(ai, target)
    local outcome = Damage.assess(ai, target, damage.damage, damage.damageType, {
      source = player, card = damage.card,
      ignoreTargetArmor = damage.card and SlashDefense.ignoresArmor(player, damage.card, effect),
    })
    return discard > Damage.value(outcome)
  end
  if hidden then return ReactiveReveal.invoke(ai, original, frame) end
end

local chooseTargets = Requests.targets

function M.active(ai, data)
  local skill, prompt, cancelable, extra = table.unpack(data)
  extra = extra or {}
  local fields = (prompt or ""):split(":")
  local key, budget = fields[1], nil
  if key == "#ziqiao__skill_wu014_1-give" then
    local count = extra.min_c_num or tonumber(fields[4])
    if not count or not Cost.select(ai, count) then return "" end
    local to = Requests.bestOutcome(ai:getEnabledTargets(), function(target)
      return Income.haoshiTarget(ai, target, count)
    end)
    if not to then return "" end
    ai:selectTarget(to, true)
    return Requests.reply(ai)
  end
  if skill == "ziqiao__fenshi_selection" then return WildLord.select(ai, extra) end
  if key == "#ziqiao-fenshi-pay" then return WildLord.pay(ai, fields[4]) end
  if skill == "choose_cards_skill" and extra.skillName == "ziqiao__skill_wei002_2"
    and WildLord.borrowing(ai) then
    return Judgment.choose(ai, false) and Requests.reply(ai) or ""
  end
  if key == "#askForPindian" or key == "#ziqiao_luyi-pindian" then
    local reply = Pindian.reply(ai, key)
    if reply ~= nil then return reply end
  end
  if key == "#ziqiao-jinchong-replace" then return Pindian.jinchong(ai, M.promptTarget(ai, fields, 3)) or "" end
  local decision = Miaoxian.active(ai, skill, key, fields, extra)
  if decision ~= nil then return decision end
  decision = BuchenFollowups.active(ai, key, fields, extra)
  if decision == nil then decision = Contests.active(ai, skill, key, extra) end
  if decision == nil then decision = Declarations.active(ai, skill, key, extra) end
  if decision == nil then decision = GeneralRequests.active(ai, skill, key, fields, extra, cancelable) end
  if decision == nil then decision = BuchenDecisions.active(ai, skill, key, fields, extra, cancelable) end
  if decision ~= nil then return decision end
  local cooperative = Cooperation.active(ai, key, fields, extra)
  if cooperative == nil then cooperative = Followups.active(ai, key, fields, extra) end
  if cooperative ~= nil then return cooperative end
  local sp = SpRequests.active(ai, skill, key, fields, extra, cancelable)
  if sp ~= nil then return sp end
  local limited = LimitedPlay.active(ai, skill, key, fields, extra)
  if limited == nil then limited = LimitedTrigger.active(ai, skill, key, fields, extra) end
  if limited ~= nil then return limited end
  if key == "#ziqiao__skill_wei008_1-judge" or key == "#ziqiao__skill_wei008_1-play" or key == "#ziqiao__skill_wei008_1-discard" then
    return AttackSkills.shensu(ai, key, extra)
  end
  if key == "#ziqiao__skill_wei013_1-damage" then
    local source = extra.extra_data and ai.room:getPlayerById(extra.extra_data.source)
    if not source then return "" end
    return chooseTargets(ai, function(target)
      local value = AttackSkills.driveTigerScore(ai, source, target)
      return value or (ai:isFriend(target) and -10 or -1)
    end)
  end
  if key == "#ziqiao__skill_shu019_2-discard" then return Qianxi.discard(ai) end
  if key == "#ziqiao__skill_shu019_2-target" then
    local color = extra.extra_data and extra.extra_data.color
    return chooseTargets(ai, function(target) return Qianxi.targetScore(ai, target, color) end)
  end
  local pack = ShiVector.active(ai, key, fields, extra)
  if pack == nil then pack = Nu.active(ai, skill, key, fields, extra) end
  if pack == nil then pack = Zongheng.active(ai, key, fields, extra) end
  if pack == nil then pack = ZonghengTriggers.active(ai, key, fields) end
  if pack == nil then pack = Buchen.active(ai, skill, key, fields, extra, cancelable) end
  if pack == nil then pack = BuchenResponse.active(ai, skill, key, extra) end
  if pack == nil then pack = BuchenBanner.active(ai, key, extra) end
  if pack == nil then pack = LordFlags.active(ai, key) end
  if pack ~= nil then return pack end
  local expansion = Expansion.active(ai, key, fields)
  if expansion ~= nil then return expansion end
  if skill == "choose_players_to_move_card_in_board" then
    if key == "#ziqiao-zhengjing-move" then
      local loser = ai.room:getPlayerById(tonumber(fields[3]))
      return Board.choosePlayers(ai, nil, Sunce.zhengjingMove(ai.player, loser), true)
    elseif key == "#ziqiao-huandou" then
      return Board.choosePlayers(ai, "e", function(from, to, id)
        return (from:getVirtualEquip(id) or Fk:getCardById(id)).sub_type == Card.SubtypeTreasure
          and Bian.canMoveEquipTo(from, to, id, ai.player)
      end, true)
    elseif key == "#ziqiao__skill_wu021_2-move" then
      return Board.choosePlayers(ai, "e", function(from, to, id)
        return not table.contains(extra.excludeIds or {}, id) and Bian.canMoveEquipTo(from, to, id, ai.player)
      end, cancelable == false)
    end
  end
  if skill == "#ziqiao__skill_han007_1_aux" then return Play.minsi(ai) end
  if key == "#ziqiao__skill_wei018_1-place" then return Play.huyuan(ai) end
  if skill == "#command_skill" and key == "#command6-select" then
    return Command.keep(ai) and Requests.reply(ai) or ""
  end
  if key == "#command1-damage" then
    return chooseTargets(ai, function(target) return Command.damageTargetScore(ai, target) end)
  end
  if key == "#ziqiao__wei024_ask" then
    local draw = Income.unknown(ai, ai.player)
    if not ai.player:canSkip(Player.Draw) or not Cost.select(ai, 1, draw * 0.6) then return "" end
    local gift = Fk:getCardById(ai:getSelectedCards()[1])
    return chooseTargets(ai, function(target)
      if not target:isHandAreaSealed() then
        return ai:hostileScore(target, 2 * draw - Cost.gainValue(ai, target, gift))
      end
    end)
  end
  if key == "#command2-give" then
    local source = M.promptTarget(ai, fields, 3)
    if not source then return "" end
    while not ai:okButtonEnabled() do
      local chosen, price
      for _, id in ipairs(ai:getEnabledCards()) do
        local value = Command.transferPrice(ai, source, id)
        if not price or value < price then chosen, price = id, value end
      end
      if not chosen then return "" end
      ai:selectCard(chosen, true)
    end
    return Requests.reply(ai)
  end
  if skill == "#ziqiao__skill_wu009_1_choose" then return Play.yinghun(ai) end
  if key == "#ziqiao__skill_wei006_2-give" then
    if not Cost.select(ai, math.min(2, #ai:getEnabledCards())) then return "" end
    return chooseTargets(ai, Triggers.targetScore(ai, key))
  end
  if skill == "virtual_viewas" and key == "#ziqiao__restore_heartland-slash" then
    local effect = Damage.effect(ai, ai.player)
    local _, target = Cards.heartland(ai, effect and effect.extra_data)
    if target then return { card = { skill = skill, subcards = {} }, targets = { target.id },
      interaction_data = "ziqiao__slash" } end
    return ""
  end
  if skill == "virtual_viewas" and key == "#ziqiao__skill_shu001_1-basic" then
    for _, name in ipairs({ "ziqiao__peach", "ziqiao__slash" }) do
      if table.contains(extra.choices or {}, name) then
        local card = Fk:cloneCard(name)
        card.skillName = extra.skillName
        local target = Cards.bestCandidate(ai, card:getAvailableTargets(ai.player, extra), function(to)
          if name == "ziqiao__peach" then
            if to == ai.player and Health.canRecover(to) then return Health.recovery(ai, to, 1) end
          else
            return Cards.scoreTarget(ai, card, to)
          end
        end)
        if target then
          return { card = { skill = skill, subcards = {} }, targets = { target.id }, interaction_data = name }
        end
      end
    end
    return ""
  end
  if skill == "virtual_viewas" and key == "#ziqiao__retinue_skill_wenhu-duel" then
    local limit = tonumber((prompt or ""):match("(%d+)$")) or 1
    local ids = StandardRetinue.duelTargets(ai, limit)
    if #ids == 0 then return "" end
    return { card = { skill = skill, subcards = {} }, targets = ids, interaction_data = "ziqiao__duel" }
  end
  if key == "#ziqiao__skill_jin022b_2-invoke" then
    local id, cost = Cost.cheapest(ai)
    if not id or cost > 4 then return "" end
    ai:selectCard(id, true)
    local card = Fk:cloneCard("ziqiao__chasing_near")
    card:addSubcard(id)
    return chooseTargets(ai, function(target)
      if not ai.player:canUseTo(card, target) then return end
      local value = Removal.effectValue(ai, card, target)
      if value and value > cost + 1 then return Cards.scoreTarget(ai, card, target) end
    end)
  end
  if key == "#ziqiao__retinue_skill_zhoucang-give" then
    local id, score
    for _, material in ipairs(ai:getEnabledCards()) do
      local card = Fk:getCardById(material)
      local value = Cost.value(ai, material) + (card.color == Card.Red and 2 or 0)
      if not score or value > score or (value == score and material < id) then id, score = material, value end
    end
    if not id then return "" end
    ai:selectCard(id, true)
    return chooseTargets(ai, function(target)
      if ai:isFriend(target) and not target:isHandAreaSealed() then return 1 / (1 + target:getHandcardNum()) end
    end)
  end
  if key == "#ziqiao__skill_qun081_1-invoke" then
    local use = parentData(ai, GameEvent.UseCard)
    if not use or not use.card then return "" end
    local id, target, value
    for _, material in ipairs(ai:getEnabledCards()) do
      local owner = ai.room:getCardOwner(material)
      for _, targetId in ipairs((extra.targetsByCard or {})[tostring(material)] or {}) do
        local to = ai.room:getPlayerById(targetId)
        if owner and ai:isEnemy(to) then
          local before = Cards.attackBenefit(ai, use.card, to, use) or 0
          local after = Cards.attackBenefit(ai, use.card, to, use, nil, 1)
          if after then
            local gear = owner:getVirtualEquip(material) or Fk:getCardById(material)
            local valueChange
            if ai.room:getCardArea(material) == Card.PlayerHand then
              valueChange = owner == ai.player and -Cost.value(ai, material) or Cost.gainValue(ai, owner, gear)
            else
              valueChange = owner == ai.player and -Removal.equipmentLoss(ai, owner, gear, material) or 1 + Board.equipScore(gear)
            end
            local payoff = after - before + valueChange
            if payoff > 0 and (not value or payoff > value) then id, target, value = material, to, payoff end
          end
        end
      end
    end
    if not id then return "" end
    ai:selectCard(id, true)
    return chooseTargets(ai, function(to) if to == target then return value end end)
  end
  if key == "#ziqiao__halberd-ask" then
    local use = parentData(ai, GameEvent.UseCard)
    if not use or not use.card then return "" end
    local expected = 0
    for _, target in ipairs(use.tos) do
      local value = Cards.attackValue(ai, use.card, target, use)
      if not value then return "" end
      expected = expected + value
    end
    for _ = 1, #extra.targets do
      local target, gain = Cards.bestTarget(ai, function(to)
        local value = Cards.attackValue(ai, use.card, to, use)
        if not value then return end
        local incremental = value - expected * (1 - SlashDefense.hitChance(ai.player, use.card, to, use))
        if incremental > 0 then return incremental end
      end)
      if not target then break end
      ai:selectTarget(target, true)
      expected = expected + gain
    end
    return Requests.reply(ai)
  end
  if skill == "choose_players_to_move_card_in_board" and (key == "#ziqiao_wei_move_board" or key == "#ziqiao_wu_move_board") then
    return Board.choosePlayers(ai)
  end
  if key == "#ziqiao__skill_jin001_2-use" then
    local id, payment = Triggers.xingtuPayment(ai, ai:getEnabledCards())
    if not id then return "" end
    ai:selectCard(id, true)
    return chooseTargets(ai, function(target)
      local healing = Triggers.xingtuTarget(ai, target)
      if healing and ai:supportScore(target, healing) + payment > 0 then return healing end
    end)
  end
  if key == "#ziqiao__skill_wei002_2-ask" or key == "#ziqiao__skill_qun010_2-ask" then
    return Judgment.choose(ai, key == "#ziqiao__skill_qun010_2-ask") and Requests.reply(ai) or ""
  end
  if key == "#ziqiao__skill_wu006_2-invoke" then
    local frame = Selection.currentCost(ai.player)
    local card = frame and frame.data and frame.data.card
    if not card then return "" end
    local byCard = extra.targetsByCard or {}
    if not Cost.select(ai, 1, ai.player.hp <= 1 and 4 or 2, function(id)
      return table.find(byCard[tostring(id)] or {}, function(targetId)
        return Cards.safeDamage(ai, card, ai.room:getPlayerById(targetId), frame.data.use)
      end) ~= nil
    end) then return "" end
    return chooseTargets(ai, function(target)
      if Cards.safeDamage(ai, card, target, frame.data.use) then
        return ai:hostileScore(target, 20 - target.hp)
      end
    end)
  end
  if skill == "choose_players_skill" then
    if key == "#ziqiao__skill_wu011_1-target" then
      local event, context = Requests.context(ai, "ziqiao__skill_wu011_1")
      if event and context and context.cost_data then
        return chooseTargets(ai, function(target)
          local _, value = Triggers.tianxiangChoice(ai, event.data, target, context.cost_data.card)
          return value
        end)
      end
    end
    if Equipment.isTargetPrompt(key) then return chooseTargets(ai, function(target)
      return Equipment.target(ai, key, target)
    end) end
    local use = (key == "#ziqiao__skill_jin012_1-targets" or key == "#ziqiao__skill_wu016_1-extra"
      or key == "#ziqiao__skill_qun002_2-extra")
      and parentData(ai, GameEvent.UseCard)
    local score, extend = Triggers.targetScore(ai, key, use)
    score = score or Expansion.targetScore(ai, key, fields)
    if score then return chooseTargets(ai, score, extend and extra.num or 1) end
  end
  if key == "#ziqiao_adaptation_support" or key == "#ziqiao_jiezhao-support" then
    return Adaptation.support(ai, extra) and Requests.reply(ai) or ""
  end
  if key == "#ziqiao_jianmu-sub" then key = "#ziqiao_adaptation_sub_target" end
  if key == "#ziqiao_adaptation_add_target" or key == "#ziqiao_adaptation_remove_target"
    or key == "#ziqiao_adaptation_sub_target" then
    local use = parentData(ai, GameEvent.UseCard)
    if not use then return "" end
    return chooseTargets(ai, function(target)
      return Adaptation.targetScore(ai, use.card, target, key, use)
    end)
  end
  if key == "#ziqiao__skill_wei004_1-choose" or key == "#ziqiao__skill_wei004_1-invoke"
    or key == "#ziqiao__skill_wei009_1-gain" then
    return chooseTargets(ai, function(target)
      return Removal.handPressure(ai, target)
    end, key == "#ziqiao__skill_wei009_1-gain" and 2 or extra.num)
  end
  if skill == "discard_skill" or skill == "choose_cards_skill" then
    if key == "#ziqiao__skill_wu011_1-discard" then
      local frame = Selection.currentCost(ai.player)
      local id = frame and Triggers.tianxiangPayment(ai, frame.data)
      if not id then return "" end
      ai:selectCard(id, true)
      return Requests.reply(ai)
    end
    if key == "#ziqiao__zhoujun-give" then return Equipment.give(ai, M.promptTarget(ai, fields, 3)) end
    if key == "#double_swords-invoke" then return Equipment.doubleSwords(ai, M.promptTarget(ai, fields, 2)) end
    if key == "#ziqiao__chixiao_sword-give" then return Equipment.chixiao(ai) end
    if key == "#ziqiao__skill_shu007_2-card" then
      local frame = Selection.currentCost(ai.player)
      local best, bestScore
      for _, id in ipairs(ai:getEnabledCards()) do
        local enemyDiscard = frame and table.find(frame.data, function(move)
          return ai:isEnemy(move.proposer) and table.find(move.moveInfo, function(info) return info.cardId == id end)
        end)
        if enemyDiscard then
          local card = ai.player:getVirtualEquip(id) or Fk:getCardById(id)
          local score = ai:hostileScore(enemyDiscard.proposer, Board.equipScore(card))
          if score and (not bestScore or score > bestScore) then best, bestScore = id, score end
        end
      end
      if not best then return "" end
      ai:selectCard(best, true)
      return Requests.reply(ai)
    elseif key == "#ziqiao__skill_wei005_1-discard" then
      local value = Triggers.luoyiValue(ai)
      if value <= 0 then return "" end
      return Cost.select(ai, 1, value, function(id)
        local name = Fk:getCardById(id).trueName
        return name ~= "slash" and name ~= "duel"
      end) and Requests.reply(ai) or ""
    elseif key == "#ziqiao__skill_wei012_1-weapon" then
      return Cost.discard(ai, 1) and Requests.reply(ai) or ""
    elseif key == "#ziqiao__skill_han001_1-discard" then
      budget = 4
    elseif key == "#ziqiao__skill_han003_1-invoke" then
      local target = M.promptTarget(ai, fields, 3)
      if not ai:isEnemy(target) or not target.faceup
        or not (Quan.hasHiddenGeneral(target) or Quan.canHideGeneralPosition(target, false)
          or Quan.canHideGeneralPosition(target, true)) then return "" end
      budget = 1.5
    elseif key == "#ziqiao__skill_qun005_1-discard" then
      if not ai.player:canSkip(Player.Play) then return "" end
      local hand = ai.player:getCardIds("h")
      local duel = Fk:cloneCard("ziqiao__duel")
      local material = function(id)
        local cost = Fk:getCardById(id)
        return cost.color ~= Card.NoColor and table.find(hand, function(other)
          local card = Fk:getCardById(other)
          if card.color == Card.NoColor or card.color == cost.color or card.trueName == "duel"
            or Cost.value(ai, other) > 3 then return false end
          local converted = duel:clone()
          converted:addSubcard(other)
          return table.find(converted:getAvailableTargets(ai.player), function(target)
            return ai:isEnemy(target) and target:isKongcheng()
          end) ~= nil
        end) ~= nil
      end
      return Cost.select(ai, 1, 2, material) and Requests.reply(ai) or ""
    elseif key == "#ziqiao__skill_jin007_2-give" then
      if not ai:isFriend(M.promptTarget(ai, fields, 3)) or ai.player:isHandAreaSealed() then return "" end
      budget = 5
    elseif key == "#ziqiao__qun011-dmg" then
      budget = 2
    elseif key == "#ziqiao__qun011-def" or key == "#ziqiao__skill_jin004_2-discard" then
      local use = parentData(ai, GameEvent.UseCard)
      local target = key == "#ziqiao__qun011-def" and M.promptTarget(ai, fields, 3) or ai.player
      if not target or not use or not use.card then return "" end
      if key == "#ziqiao__qun011-def" then
        if Nullification.prevent(ai, use, { target }) <= Diplomacy.pointsPerCard then return "" end
      else
        if not Triggers.protects(ai, use, target) then return "" end
        if target.hp <= 1 or not ai:isEnemy(use.from) or not use.card.is_damage_card
          or Damage.cardAmount(use.card, use, use.from) <= 1 + target.shield then return "" end
        budget = 2
      end
    elseif key == "#ziqiao__skill_jin010_1-cards" then
      local target = M.promptTarget(ai, fields, 2)
      return Cost.select(ai, 1, 2, function(id) return Triggers.shangshiMaterial(ai, target, id) end)
        and Requests.reply(ai) or ""
    elseif key == "#ziqiao__skill_wu013_1-place" then
      local suits = table.map(ai.player:getPile("创"), function(id) return Fk:getCardById(id).suit end)
      if Cost.select(ai, 1, nil, function(id) return not table.contains(suits, Fk:getCardById(id).suit) end) then
        return Requests.reply(ai)
      end
    elseif key == "#ziqiao__retinue_skill_lujiang_shangjia-discard" then
      local isNotSlash = function(id) return Fk:getCardById(id).trueName ~= "slash" end
      local count = extra.min_num or 1
      if #table.filter(ai:getEnabledCards(), isNotSlash) >= count and Cost.select(ai, count, nil, isNotSlash) then
        return Requests.reply(ai)
      end
    elseif key == "#axe-invoke" then
      local target = M.promptTarget(ai, fields, 3)
      local effect = Damage.effect(ai, target)
        or { from = ai.player, to = target, card = Fk:cloneCard("ziqiao__slash") }
      budget = Triggers.axeBudget(ai, effect)
      if not budget then return "" end
    elseif key == "#ziqiao__skill_han012_1-recast" or key == "#ziqiao__taigong_tactics-recast" then
      return Cost.select(ai, extra.min_num or 1, 2, nil, nil, Cost.replacementValue) and Requests.reply(ai) or ""
    elseif key == "#ziqiao__retinue_skill_jinfanjun-discard" then
      budget = 3
    elseif key == "#ziqiao__skill_wei009_1-discard-draw" then
      local player = ai.player
      local gains = {}
      for _, target in ipairs(ai.room:getPresentPlayers()) do
        local rank, benefit = Removal.handPressure(ai, target)
        if rank and rank > 0 then
          table.insert(gains, { rank = rank, benefit = benefit, seat = target.seat })
        end
      end
      -- Price the same two targets the subsequent selection will take.
      table.sort(gains, function(a, b)
        if a.rank == b.rank then return a.seat < b.seat end
        return a.rank > b.rank
      end)
      budget = -Income.drawPhaseCount(ai, player) * Income.unknown(ai, player)
      for i = 1, math.min(2, #gains) do budget = budget + gains[i].benefit end
      if budget <= 0 then return "" end
    elseif key == "#ziqiao__skill_wei009_1-discard-judge" then
      local player = ai.player
      budget = 0
      for _, id in ipairs(player:getCardIds("j")) do
        local card = player:getVirtualEquip(id) or Fk:getCardById(id)
        if Board.harmfulDelay(card) then
          budget = math.max(budget, 2 * Delayed.phaseWeight(ai, player))
        elseif card.trueName == "lightning" and Delayed.hasJuxian(ai, player) then
          budget = math.max(budget, Removal.judgeValue(ai, player, card) or 0)
        end
      end
      if budget <= 0 then return "" end
    elseif key == "#ziqiao__skill_wei009_1-discard-discard" then
      if ai.player:getHandcardNum() - ai.player:getMaxCards() < 3 then return "" end
      return Cost.select(ai, 1, 2, function(id)
        return ai.room:getCardArea(id) == Card.PlayerHand
      end) and Requests.reply(ai) or ""
    elseif key == "#ziqiao__skill_wei016_1-discard" then
      if not ai:isEnemy(M.promptTarget(ai, fields, 3)) then return "" end
      budget = 2
    elseif key == "#ziqiao__skill_qun012_1-discard-self" then
      local frame = Selection.currentCost(ai.player)
      if not frame then return "" end
      local selected, cost = Cost.discard(ai, 1)
      if not selected then return "" end
      local value = Triggers.beigeValue(ai, frame.data, ai:getSelectedCards()[1])
      return value > cost and Requests.reply(ai) or ""
    elseif key == "#ziqiao__skill_jin012_1-discard" then
      budget = Triggers.ciweiBudget(ai)
      if not budget then return "" end
    elseif key == "#ziqiao__skill_shu006_2-discard" then
      local sacrifice = ai:getEnabledCards()
      local canJink = table.find(ai.player:getCardIds("h"), function(id)
        local card = Fk:getCardById(id)
        return card.trueName == "jink" and not table.contains(sacrifice, id) and not ai.player:prohibitUse(card)
      end)
      if not canJink then return "" end
      budget = ai.player.hp <= 1 and 6 or 3
    elseif key == "#ziqiao__retinue_skill_huangjin_leishi-discard" then
      local frame = Selection.currentCost(ai.player)
      local damage = frame and frame.data
      if not damage or not ai:isFriend(damage.from) or not ai:isEnemy(damage.to) then return "" end
      local options = { source = damage.from, card = damage.card, alreadyChained = damage.chain }
      local before = Damage.assess(ai, damage.to, damage.damage, damage.damageType, options)
      local after = Damage.assess(ai, damage.to, damage.damage + 1, damage.damageType, options)
      if not Damage.worth(after) then return "" end
      local draw = Income.unknown(ai, damage.from)
      budget = (Damage.value(after) - Damage.value(before) + draw) / 2
    elseif key == "#ziqiao__skill_wei001_1-discard" then
      local damage = parentData(ai, GameEvent.Damage)
      local card = damage and damage.card
      if not card then return "" end
      budget = Reactions.damageCardValue(ai, ai.player, card) - 0.01
    elseif key == "#ziqiao__skill_qun023_2-invoke" then
      local source = M.promptTarget(ai, fields, 3)
      if not ai:isEnemy(source) then return "" end
      local _, value = Cards.bestCandidate(ai, Fudi.damageCandidates(ai.player, source), function(to)
        return Damage.enemyValue(ai, to, 1, fk.NormalDamage, { source = ai.player })
      end)
      local gift = Income.unknown(ai, source)
      if not value or value <= gift then return "" end
      budget = value - gift
    elseif key == "#fire_attack-discard" then
      local target = M.promptTarget(ai, fields, 2)
      local effect = Damage.effect(ai, target)
      local outcome = Cards.damageOutcome(ai, effect and effect.card or Fk:cloneCard("ziqiao__fire_attack"), target, effect)
      if not outcome or not Damage.worth(outcome) then return "" end
      budget = Damage.value(outcome)
      if effect and table.contains(effect.card.skillNames, "ziqiao__skill_han061_2") then
        budget = budget + Income.drawValue(ai, ai.player, 2)
      end
    elseif key == "#ziqiao_pingjiang-discard" then
      local target = M.promptTarget(ai, fields, 3)
      local frame = Selection.currentCost(ai.player)
      local damage = (frame and frame.data) or parentData(ai, GameEvent.Damage)
      if not target or not damage or target.chained or not (target == ai.player or ai:isFriend(target)) then
        return ""
      end
      local options = { source = damage.from, card = damage.card, alreadyChained = damage.chain }
      local before = Damage.assess(ai, target, damage.damage, damage.damageType or fk.NormalDamage, options)
      if not before.unsafe and (before.direct <= target.shield or before.balance >= -1) then return "" end
      budget = before.unsafe and 12 or math.min(-before.balance - 0.5, damage.damage >= 2 and 7 or 5)
    elseif cancelable and extra.skillName ~= "phase_discard" then
      return
    end
    local select = skill == "discard_skill" and Cost.discard or Cost.select
    if select(ai, extra.min_num or 1, budget) then return Requests.reply(ai) end
    return ""
  end
  if key == "#ziqiao__triblade-invoke" then
    local target, value = Cards.bestTarget(ai, function(to)
      return Damage.enemyValue(ai, to, 1, fk.NormalDamage, { source = ai.player })
    end)
    if not target or not Cost.select(ai, 1, value) then return "" end
    ai:selectTarget(target, true)
    return Requests.reply(ai)
  end
  if key == "#ziqiao__taigong_tactics-choose" then
    return chooseTargets(ai, function(target)
      if ai:isFriend(target) and target.chained then return 20 - target.hp end
    end)
  end
  if key == "#ziqiao__retinue_skill_fuxin_sishi-slash" or key == "#ziqiao__retinue_skill_fuxin_sishi-slash-invoke" then
    local slash = Fk:cloneCard("ziqiao__slash")
    return chooseTargets(ai, function(target)
      return Cards.scoreTarget(ai, slash, target)
    end)
  end
end

function M.play(ai, stage)
  if stage == "attack_prep" or stage == "last" then
    local reply = WildLord.play(ai, stage)
    if reply then return reply end
  end
  if stage == "draw" then
    local reply = ShiVector.consumeEdict(ai)
    if reply then return reply end
  end
  local marker = HegemonyMarks.play(ai, stage)
  if marker then return marker end
  local flag = LordFlags.play(ai, stage)
  if flag then return flag end
  Declarations.prepare(ai, activeButtons)
  local buttons = ai:getEnabledSkills()
  table.sort(buttons)
  for _, button in ipairs(buttons) do
    -- 同名实例共用决策。实际选择和回包保留各自的按钮与使用次数。
    local name = SameName.canonicalHistoryKey(button)
    local sp = Contests.play(ai, name, stage, button) or GeneralActions.play(ai, name, stage, button)
      or Declarations.play(ai, name, stage, button) or Miaoxian.play(ai, name, stage, button)
      or SpPlay.play(ai, name, stage, button)
    if sp then return sp end
    if name == "ziqiao__skill_em_wu010_3" and stage == "disrupt" then
      local reply = Pindian.zhengjing(ai, button)
      if reply then return reply end
    end
    if LimitedPlay.playsAt(name, stage) then
      local reply = LimitedPlay.play(ai, name, stage, button)
      if reply then return reply end
    elseif Buchen.playsAt(name, stage) then
      local reply = Buchen.play(ai, name, button)
      if reply then return reply end
    elseif SkillEffects.playsAt(name, stage) then
      local reply = Play.play(ai, name, stage, button) or StandardRetinue.play(ai, button)
        or Cooperation.play(ai, name, button) or Expansion.play(ai, name, button)
        or ShiVector.play(ai, name, button) or Nu.play(ai, name, stage, button)
        or Zongheng.play(ai, name, button) or ZonghengTriggers.play(ai, name, button)
        or BuchenBanner.play(ai, button, stage) or ArraySummon.play(ai, button, stage)
      if reply then return reply end
    end
  end
end

function M.cooperativeAlliance(ai)
  return SpPlay.alliance(ai) or Play.alliance(ai, true)
end

function M.fallbackAlliance(ai)
  return Play.alliance(ai, false)
end

function M.arrange(ai, data)
  local ordered = BuchenDecisions.arrange(ai, data)
  if ordered then return ordered end
  if data.poxi_type == "ziqiao_shelie" then
    local remaining, chosen, suits = {}, {}, {}
    local cards = table.connect(table.unpack(data.cards))
    table.sort(cards, function(a, b)
      local va, vb = Cost.value(ai, a), Cost.value(ai, b)
      if va == vb then return a < b end
      return va > vb
    end)
    for _, id in ipairs(cards) do
      local suit = Fk:getCardById(id).suit
      if suit ~= Card.NoSuit and not suits[suit] and #chosen < data.capacities[2] then
        table.insert(chosen, id)
        suits[suit] = true
      else
        table.insert(remaining, id)
      end
    end
    return { remaining, chosen }
  end
  local request = ai.room.current_request
  local name = request and request.focus_text
  local arranged = Panels.arrange(ai, data, name)
  if arranged then return arranged end
  local immediateDraw = name == "ziqiao__foresight_skill" or name == "ziqiao__skill_weiwu050_2"
  if #data.names ~= 2 or data.names[1] ~= "Top" or data.names[2] ~= "Bottom"
    or data.pattern ~= "." or data.poxi_type ~= "" then return end
  if name == "ziqiao__skill_shujin083_1" then
    local arranged = Followups.arrange(ai, data)
    if arranged then return arranged end
  end
  if not immediateDraw and (ai.room.current ~= ai.player
    or ai.player.phase == Player.Finish or #ai.player:getCardIds("j") > 0) then return end
  if immediateDraw and ai.player:isHandAreaSealed() then return end
  local cards = table.connect(table.unpack(data.cards))
  table.sort(cards, function(a, b)
    local va, vb = Cost.value(ai, a), Cost.value(ai, b)
    if va == vb then return a < b end
    return va > vb
  end)
  local top, bottom = {}, {}
  local upper = math.min(data.capacities[1], #cards - data.limits[2])
  local lower = math.max(data.limits[1], #cards - data.capacities[2])
  local preferred = 2
  if immediateDraw then
    local unknown = Income.unknown(ai, ai.player)
    preferred = #table.filter(cards, function(id) return Cost.value(ai, id) >= unknown end)
  end
  local topCount = math.max(lower, math.min(preferred, upper))
  for _, id in ipairs(cards) do
    table.insert(#top < topCount and top or bottom, id)
  end
  return { top, bottom }
end

function M.chosen(ai, data)
  local target, areas, prompt = table.unpack(data)
  if type(target) == "number" then target = ai.room:getPlayerById(target) end
  local fields = (prompt or ""):split(":")
  local key = fields[1]
  if key == "#ziqiao__unexpectation-show" and target then
    local use = parentData(ai, GameEvent.UseCard)
    local chosen = Unexpectation.choose(ai, use and use.card, target, use)
    if chosen then return chosen end
  end
  local retinueChoice = StandardRetinue.chosen(ai, key, target)
  if retinueChoice ~= nil then return retinueChoice end
  if target then
    local chosen = BuchenFollowups.chosen(ai, key, target, areas)
      or GeneralRequests.chosen(ai, key, target, areas) or BuchenDecisions.chosen(ai, key, target, areas)
    if chosen then return chosen end
    local sp = SpRequests.chosen(ai, key, target, areas)
    if sp ~= nil then return sp end
    local pack = ShiVector.chosen(ai, key, target, areas) or Nu.chosen(ai, key, target, areas)
      or Zongheng.chosen(ai, key, fields, target, areas) or ZonghengTriggers.chosen(ai, key, fields, target, areas)
      or Buchen.chosen(ai, key, fields, target, areas) or LordFlags.chosen(ai, key, target, areas)
    if pack then return pack end
  end
  if key == "#ziqiao__skill_wu022_1-card" and target then
    local ids = type(areas) == "string" and target:getCardIds(areas) or Requests.publicCards(areas)
    return require("packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.phase_decisions").diaoduCard(ai, target, ids)
  end
  if type(areas) == "table" and target then
    local ids = {}
    if key == "#ziqiao__retinue_skill_hucheer-choose" or key == "#ziqiao__skill_wu019_1-card"
      or key == "#ziqiao_quan_discard_equip" or key == "#ziqiao_quan_discard_judge" then
      for _, group in ipairs(areas.card_data or {}) do table.insertTable(ids, group[2]) end
      if key ~= "#ziqiao__retinue_skill_hucheer-choose" then return Expansion.lowestZoneCard(ai, ids) end
      return Expansion.chooseEquip(ai, target, ids)
    end
  end
  if prompt == "#ziqiao__skill_wu015a_2-give" and type(areas) == "table" then
    local best, value
    for _, group in ipairs(areas.card_data or {}) do
      for _, id in ipairs(group[2]) do
        local score = Cost.value(ai, id)
        if not value or score < value or (score == value and id < best) then best, value = id, score end
      end
    end
    return best
  end
  if prompt == "#ziqiao__skill_jin001_1-choose" and ai:isEnemy(target) and type(areas) == "table" then
    local best, bestScore
    for _, group in ipairs(areas.card_data) do
      for _, id in ipairs(group[2]) do
        local score = Board.equipScore(target:getVirtualEquip(id) or Fk:getCardById(id))
        if not bestScore or score > bestScore then best, bestScore = id, score end
      end
    end
    return best
  end
  if not target then return end
  local obtains = key == "#ziqiao__chasing_near-choose-prey" or key == "#ziqiao__skill_wei002_1-choose"
    or key == "#ziqiao__skill_jin011_1-hand" or key == "#ziqiao__skill_wei004_1-take"
    or key == "#ziqiao__skill_wei009_1-take"
    or (key == "#AskForChooseCard" and fields[4] == "snatch_skill")
  if obtains then return Removal.loot(ai, target, areas) end
  if prompt == "#ziqiao__skill_wei018_1-card" and target == ai.player and type(areas) == "table" then
    local id = Removal.pick(ai, target, "j", false)
    if id and table.find(areas.card_data or {}, function(group) return table.contains(group[2], id) end) then return id end
  end
  if key == "#ziqiao__skill_jin003_1-discard-card"
    or key == "#ziqiao__chasing_near-choose-discard"
    or (key == "#AskForChooseCard" and fields[4] == "dismantlement_skill") then
    return Removal.choose(ai, target, areas, false)
  end
  if type(areas) ~= "string" then return end
  if key == "#ziqiao_ice_damage_skill-discard" then
    return Removal.iceCard(ai, target)
  elseif key == "#ziqiao__skill_shu022_2-obtain" then
    local chosen = Removal.pick(ai, target, areas, true)
    if chosen then return chosen end
    if ai:isFriend(target) and not target:isKongcheng() then return -1 end
  elseif key == "#ziqiao__skill_wu021_1-discard" then
    return Removal.pick(ai, target, areas, false)
  elseif key == "#ziqiao__em_wu001_jubao-obtain" then
    return Expansion.jubaoCard(ai, target, areas)
  end
  if key == "#ziqiao__skill_qun006_1-card" then return Removal.pick(ai, target, areas, true) end
  if key == "#ziqiao__skill_qun008_2-ask" then return Removal.pick(ai, target, "e", false) end
  if key == "#ziqiao__skill_qun001_2-card" then return Removal.pick(ai, target, areas, false, true) end
  local removal = key == "#ziqiao__skill_jin011_1-equip"
    or key == "#ziqiao__skill_qun016_1-card" or key == "#ziqiao__skill_wei003_1-discard" or key == "#ziqiao__skill_shu012_1-discard"
    or key == "#ziqiao__skill_wei018_1-card" or key == "#ziqiao__skill_han009_1-discard"
    or key == "#ziqiao__skill_han009_1-counter" or key == "#ziqiao__skill_jin005_2-discard"
    or key == "#ziqiao_adaptation_discard_equip"
  if removal then
    local id = Removal.pick(ai, target, areas, false)
    if id then return id end
  end
  if not ai:isEnemy(target) then return end
  if (removal or key == "#ziqiao__retinue_skill_xiyuanjun-card")
    and areas:find("h", 1, true) and not target:isKongcheng() then
    return -1 -- The engine randomly chooses the hidden hand card.
  end
end

function M.poxi(ai, data)
  local selected = Contests.poxi(ai, data) or BuchenDecisions.poxi(ai, data)
  if selected then return selected end
  local cooperative = Cooperation.poxi(ai, data)
  if cooperative == nil then cooperative = Followups.poxi(ai, data) end
  if cooperative ~= nil then return cooperative end
  local sp = SpRequests.poxi(ai, data)
  if sp ~= nil then return sp end
  local limited = LimitedPlay.poxi(ai, data)
  if limited ~= nil then return limited end
  local retinue = StandardRetinue.poxi(ai, data)
  if retinue ~= nil then return retinue end
  return Zongheng.poxi(ai, data) or Buchen.poxi(ai, data) or BuchenBanner.poxi(ai, data) or LordFlags.poxi(ai, data)
end

function M.choice(ai, data)
  local choices, _, limits, _, skillName, prompt = table.unpack(data)
  if prompt == "#HegRevealGenerals" then ai.alsoReveal = nil end
  if skillName == "ziqiao__tianxia_fenshilu" then return WildLord.choice(ai, choices) end
  local fields = (prompt or ""):split(":")
  local decision = Miaoxian.choice(ai, skillName, choices, fields)
    or BuchenFollowups.choice(ai, skillName, choices)
    or Contests.choice(ai, fields[1]) or GeneralRequests.choice(ai, skillName, choices, fields)
    or BuchenDecisions.choice(ai, skillName, choices, fields)
  if decision ~= nil then return decision == "" and {} or {decision} end
  local cooperative = Cooperation.choice(ai, choices, fields)
  if cooperative == nil then cooperative = Followups.choice(ai, choices, fields) end
  if cooperative then return { cooperative } end
  local sp = SpRequests.choice(ai, choices, fields[1], fields)
  if sp ~= nil then return sp end
  if prompt == "#HegRevealGenerals" and skillName == "ziqiao__skill_wei084_1" then
    return { ZonghengTriggers.revealWanggui(ai, choices) }
  end
  if prompt == "#HegRevealGenerals" and table.find(choices, function(option)
    return option:startsWith("ziqiao_wild_ascend::")
  end) then
    local pick = Diplomacy.wildAllegiance(ai, choices)
    return table.contains(choices, pick) and { pick } or {}
  end
  if prompt == "#HegRevealGenerals" or prompt == "#ZiqiaoTurnRevealAlso" then
    if skillName == "heg_rule" and prompt == "#ZiqiaoTurnRevealAlso" and ai.alsoReveal then
      return {EarlyReveal.turn(ai, choices, true)}
    end
    local reveal = AttackProtection.reveal(ai, choices, prompt == "#ZiqiaoTurnRevealAlso")
    if reveal then return { reveal } end
    if skillName == "heg_rule" then
      local plan = EarlyReveal.turn(ai, choices, prompt == "#ZiqiaoTurnRevealAlso", LordFlags.turnReveal(ai, choices))
      if plan then return { plan } end
    end
  end
  if prompt == "#ziqiao_adaptation_ignore" then
    return { Adaptation.ignoreChoice(ai, parentData(ai, GameEvent.UseCard), choices) or choices[1] }
  end
  if prompt == "#ziqiao__bronze_sparrow-choose" then
    local pick = Adaptation.bronzeSparrow(ai, parentData(ai, GameEvent.UseCard), choices)
    return pick and { pick } or {}
  end
  if skillName == "replace_equip" then
    local use = parentData(ai, GameEvent.UseCard)
    if use and use.card.name == "ziqiao__crossbow" then
      local index = Cards.crossbowReplacement(ai)
      local pick = index and table.find(choices, function(choice)
        return choice:startsWith("#EquipmentChoice:" .. index .. ":")
      end)
      if pick then return { pick } end
    end
    if use and use.card.sub_type == Card.SubtypeTreasure then
      local player = ai.player
      local equipped = player:getEquipments(Card.SubtypeTreasure)
      local index = table.findIndex(equipped, function(id)
        return WonderMap.matches(player:getVirtualEquip(id) or Fk:getCardById(id))
      end)
      if index > 0 and WonderMap.equippedValue(ai, player) < 3 then
        local pick = table.find(choices, function(choice) return choice:startsWith("#EquipmentChoice:" .. index .. ":") end)
        if pick then return { pick } end
      end
    end
  end
  local pick = ArraySummon.choice(ai, skillName, choices, fields, EarlyReveal.respond)
    or ShiVector.choice(ai, skillName, choices, fields) or Nu.choice(ai, skillName, choices)
    or ZonghengTriggers.choice(ai, skillName, choices, fields)
    or Buchen.choice(ai, skillName, choices, fields[1])
    or BuchenResponse.choice(ai, skillName, choices)
    or BuchenBanner.choice(ai, skillName, choices)
    or LordFlags.choice(ai, skillName, choices, fields[1])
    or Command.issueChoice(ai, skillName, choices) or Triggers.choice(ai, choices, fields)
    or Expansion.choice(ai, choices, fields)
  if fields[1] == "#ziqiao__skill_shu008_1-choice" or fields[1] == "#ziqiao__skill_shu013_1-choice" then
    pick = Triggers.slashChoice(ai, fields, parentData(ai, GameEvent.UseCard))
  elseif fields[1] == "#ziqiao__skill_wu010_2-choice" then
    pick = Pindian.yingyang(ai, parentData(ai, GameEvent.Pindian))
  end
  if prompt == "#ziqiao__skill_han009_1-options" then
    local use = parentData(ai, GameEvent.UseCard)
    local to = use and #use.tos == 1 and use.tos[1]
    local _, value
    if to then _, value = Removal.pick(ai, to, "he", false) end
    pick = value and value > Income.unknown(ai, ai.player) and "#ziqiao__skill_han009_1-discard" or "#ziqiao__skill_han009_1-draw"
  elseif fields[1] == "#ziqiao__skill_wu011_1-option" then
    local event, context = Requests.context(ai, "ziqiao__skill_wu011_1")
    local cost = context and context.cost_data
    if event and cost and cost.to then
      pick = Triggers.tianxiangChoice(ai, event.data, cost.to, cost.card, choices)
    end
  elseif skillName == "known_both" and fields[1] == "#known_both-choice" then
    local target = M.promptTarget(ai, fields, 3)
    if ai:isEnemy(target) and table.contains(choices, "known_both_hand") then
      pick = "known_both_hand"
    else
      pick = choices[1]
    end
  elseif skillName == "do_command" then
    pick = Command.choice(ai, choices)
  elseif skillName == "trigger" then
    pick = choices[1]
  elseif skillName == "ziqiao__restore_heartland_skill" then
    local effect = Damage.effect(ai, ai.player)
    local slash, _, draw = Cards.heartland(ai, effect and effect.extra_data)
    pick = table.contains(choices, "restore_heartland_slash") and slash > draw and "restore_heartland_slash"
      or "restore_heartland_draw"
  elseif fields[1] == "#ziqiao__skill_han013_1-choice" then
    pick = AttackSkills.fenyueFailure(ai)
  elseif skillName == "ziqiao__retinue_skill_qingzhou_jingrui"
    and (prompt or ""):startsWith("#ziqiao__retinue_skill_qingzhou_jingrui-choose:") then
    local discard = "#ziqiao__retinue_skill_qingzhou_jingrui-option-discard"
    local damage = "#ziqiao__retinue_skill_qingzhou_jingrui-option-damage"
    if table.contains(choices, discard) and table.contains(choices, damage) then
      local player, source = ai.player, M.promptTarget(ai, fields, 2)
      local _, discardValue = Requests.bestCard(player:getCardIds("h"), function(id)
        if not player:prohibitDiscard(id) then return -Cost.value(ai, id) end
      end)
      local outcome = Damage.assess(ai, player, 1, fk.NormalDamage, { source = source })
      pick = discardValue and (outcome.unsafe or discardValue >= Damage.value(outcome)) and discard or damage
    else
      pick = choices[1]
    end
  elseif skillName == "ziqiao__drowning" then
    local player = ai.player
    local effect = Damage.effect(ai, player)
    local loss = Reactions.equipmentLoss(ai)
    if effect and effect.from and table.contains(effect.card.skillNames, "ziqiao__skill_han061_2")
      and not (effect.use and effect.use.ziqiao_daofa) then
      loss = loss - Diplomacy.resourceScore(ai, effect.from, Income.drawValue(ai, effect.from, 2))
    end
    local accept, outcome
    if effect then accept, outcome = Damage.acceptIncoming(ai, effect, loss) end
    if outcome and (accept or (not outcome.propagates and not outcome.unsafe
      and player.hp > 2 and loss >= -Damage.value(outcome) + Health.baseUnit(ai) / 2)) then
      pick = table.find(choices, function(choice) return choice:startsWith("ziqiao__drowning_damage:") end)
    else
      pick = "ziqiao__drowning_throw"
    end
  end
  if pick and table.contains(choices, pick) and limits[1] == 1 then return { pick } end
end

return M
