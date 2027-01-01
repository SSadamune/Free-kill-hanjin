-- HAN028 许劭 · 声威
-- 你的势力和其他势力的角色进行拼点时，你可以令双方势力其余角色各弃置一张牌，
-- 双方点数各增加其势力弃置牌点数（可超过13）。
-- 优先级 0.5：保证拼点双方自身修改点数的技能（默认优先级 1，封顶 13）先结算，
-- 再由声威追加各方弃牌点数且允许超过 13。
local H = require "packages.hegemony.util"
local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_han028_2",
}
skill.ziqiaoImplemented = true

local function sideOthers(room, fighter)
  if fighter == nil or fighter.kingdom == "unknown" then return {} end
  return table.filter(room:getPresentPlayers(), function(other)
    return other ~= fighter and H.compareKingdomWith(fighter, other)
  end)
end

local function canDiscardAny(player)
  return SharedDiscard.check(player, {
    skill_name = skill.name,
    discard_mode = "effect",
    include_equip = true,
    min_num = 1,
    max_num = 1,
  }).executable
end

local function matchedPair(player, data)
  if player == nil or player.kingdom == "unknown" or data == nil or data.from == nil then return nil end
  local from = data.from
  for _, to in ipairs(data.tos or {}) do
    local res = data.results and data.results[to]
    if res and res.toCard and data.fromCard then
      local fromAlly = H.compareKingdomWith(player, from)
      local toAlly = H.compareKingdomWith(player, to)
      if fromAlly ~= toAlly then
        return from, to
      end
    end
  end
  return nil
end

skill:addEffect(fk.PindianCardsDisplayed, {
  global = true,
  priority = 0.5,
  anim_type = "control",
  can_trigger = function(self, event, target, player, data)
    if player == nil or not player:hasSkill(skill.name) or not SP.present(player) then return false end
    local from, to = matchedPair(player, data)
    if not from or not to then return false end
    local room = player.room
    local actors = table.connect(sideOthers(room, from), sideOthers(room, to))
    return table.find(actors, canDiscardAny) ~= nil
  end,
  on_cost = function(self, event, target, player, data)
    local from, to = matchedPair(player, data)
    if not from or not to then return false end
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_han028_2-invoke:" .. from.id .. ":" .. to.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local from, to = matchedPair(player, data)
    if not from or not to then return end
    local fromOthers = sideOthers(room, from)
    local toOthers = sideOthers(room, to)
    local sideOf = {}
    local actors = {}
    for _, p in ipairs(fromOthers) do
      sideOf[p] = "from"
      table.insert(actors, p)
    end
    for _, p in ipairs(toOthers) do
      if not sideOf[p] then
        sideOf[p] = "to"
        table.insert(actors, p)
      end
    end
    room:sortByAction(actors)

    local bonusFrom, bonusTo = 0, 0
    for _, actor in ipairs(actors) do
      if SP.present(actor) and canDiscardAny(actor) then
        local ids = room:askToDiscard(actor, {
          min_num = 1,
          max_num = 1,
          include_equip = true,
          discard_mode = "effect",
          skip = true,
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_han028_2-discard",
        })
        if ids and #ids > 0 then
          local card = Fk:getCardById(ids[1])
          local pts = card and card.number or 0
          if SharedDiscard.discardAndCount(actor, ids, skill.name) > 0 and pts > 0 then
            if sideOf[actor] == "from" then
              bonusFrom = bonusFrom + pts
            else
              bonusTo = bonusTo + pts
            end
          end
        end
      end
    end

    if bonusFrom > 0 and data.fromCard then
      local orig = data.fromCard.number
      data.fromCard.number = orig + bonusFrom
      room:sendLog {
        type = "#ChangePindianNumber",
        to = { from.id },
        arg = skill.name,
        arg2 = orig,
        arg3 = data.fromCard.number,
        toast = true,
      }
    end
    local res = data.results and data.results[to]
    if bonusTo > 0 and res and res.toCard then
      local orig = res.toCard.number
      res.toCard.number = orig + bonusTo
      room:sendLog {
        type = "#ChangePindianNumber",
        to = { to.id },
        arg = skill.name,
        arg2 = orig,
        arg3 = res.toCard.number,
        toast = true,
      }
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_han028_2-invoke"] = "声威：你可以令 %src 与 %dest 双方势力的其余角色各弃一张牌并增加各自拼点点数",
  ["#ziqiao__skill_han028_2-discard"] = "声威：弃置一张牌，将该牌点数加至本方拼点点数",
}

return skill
