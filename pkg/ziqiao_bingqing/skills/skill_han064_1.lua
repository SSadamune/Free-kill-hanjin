local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = "ziqiao__skill_han064_1" }
skill.ziqiaoImplemented = true

local function cardOf(data, who)
  if data.from == who then return data.fromCard end
  return data.results[who] and data.results[who].toCard
end

local function eligible(p, who)
  return who ~= p and (who == p:getNextAlive() or who == p:getLastAlive() or H.compareKingdomWith(p, who))
end

local function participants(p, data)
  local list = { data.from, table.unpack(data.tos) }
  return table.filter(list, function(who)
    local card = cardOf(data, who)
    return eligible(p, who) and card and card:getEffectiveId()
  end)
end

local function replacementCards(p, data)
  local ids = p:getCardIds("h")
  if data.fromCard then table.removeOne(ids, data.fromCard:getEffectiveId()) end
  for _, result in pairs(data.results) do
    if result.toCard then table.removeOne(ids, result.toCard:getEffectiveId()) end
  end
  return ids
end

skill:addEffect(fk.PindianCardsDisplaying, {
  -- 同一引擎入口也承载亮出时修改点数的技能。先确定亮出的牌，再进行点数修正。
  priority = 2,
  can_trigger = function(self, event, target, p, data)
    return p:hasSkill(skill.name) and #participants(p, data) > 0
  end,
  on_cost = function(self, event, target, p, data)
    local list = participants(p, data)
    for i, who in ipairs(list) do
      if p.room:askToSkillInvoke(p, { skill_name = skill.name, prompt = "#ziqiao-jinchong-view::" .. who.id }) then
        event:setCostData(self, { list = list, first = i })
        return true
      end
    end
  end,
  on_use = function(self, event, target, p, data)
    local room, cost = p.room, event:getCostData(self)
    data.ziqiao_jinchong = data.ziqiao_jinchong or {}
    local watched = data.ziqiao_jinchong[p.id] or {}
    data.ziqiao_jinchong[p.id] = watched
    for i = cost.first, #cost.list do
      local who = cost.list[i]
      if p.dead then break end
      if eligible(p, who) and (i == cost.first or room:askToSkillInvoke(p, {
        skill_name = skill.name, prompt = "#ziqiao-jinchong-view::" .. who.id,
      })) then
        local original = cardOf(data, who):getEffectiveId()
        watched[who.id] = true
        room:viewCards(p, { cards = { original }, skill_name = skill.name, prompt = "#ziqiao-jinchong-face::" .. who.id })
        local choices = replacementCards(p, data)
        if #choices > 0 then
          local selection = room:askToCards(p, { min_num = 1, max_num = 1, pattern = tostring(Exppattern{ id = choices }), cancelable = true,
            skill_name = skill.name, prompt = "#ziqiao-jinchong-replace::" .. who.id })
          local id = selection[1]
          if id and table.contains(choices, id) and table.contains(replacementCards(p, data), id) then
            local real = Fk:getCardById(id)
            local card = real:clone(real.suit, real.number)
            card:addSubcard(id)
            -- 原生拼点已缓存原持有者及旧牌 ID。旧牌回到董贵人手里后，该旧移动自然失效。
            -- 新牌暗置于处理区；稍后原生拼点统一公布每个人实际使用的牌。
            room:moveCards({
              ids = { original }, from = room:getCardOwner(original), to = p, toArea = Card.PlayerHand,
              moveReason = fk.ReasonPrey, proposer = p, skillName = skill.name, moveVisible = false,
            }, {
              ids = { id }, from = p, toArea = Card.Processing, moveReason = fk.ReasonPindian,
              proposer = p, skillName = skill.name, moveVisible = false,
            })
            if room:getCardArea(id) == Card.Processing then
              if who == data.from then data.fromCard = card else data.results[who].toCard = card end
            end
          end
        end
      end
    end
  end,
})

skill:addEffect(fk.PindianResultConfirmed, {
  global = true, is_delay_effect = true, mute = true,
  can_trigger = function(self, event, target, p, data)
    if p.dead or not data.winner then return false end
    local pd = p.room.logic:getCurrentEvent():findParent(GameEvent.Pindian, true)
    local watched = pd and (pd.data.ziqiao_jinchong or {})[p.id]
    return watched and watched[data.winner.id]
  end,
  on_trigger = function(self, event, target, p)
    p:drawCards(1, skill.name)
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao-jinchong-view"] = "近宠：你可以观看 %dest 的拼点牌",
  ["#ziqiao-jinchong-face"] = "近宠：这是 %dest 的拼点牌",
  ["#ziqiao-jinchong-replace"] = "近宠：你可以用一张手牌替换 %dest 的拼点牌",
}
return skill
