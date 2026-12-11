-- 先完成暗将明置与势力声明，再把可支付的回包交给原生 SkillEffect 记次。
-- 独立事件保留“明置后”的延迟时机，直到本次交牌与后续结算结束。
local Confirm = GameEvent:subclass("QiaoConfirmMizhao")
local name = "qiao__skill_han001_2"

local function ownsDistinct(player, ids)
  local owned, seen = player:getCardIds("he"), {}
  for _, id in ipairs(ids) do
    if seen[id] or not table.contains(owned, id) then return false end
    seen[id] = true
  end
  return true
end

function Confirm:main()
  local room, data = self.room, self.data
  local player, reply, skill = data.player, data.reply, Fk.skills[name]
  local ids = table.simpleClone(reply.card.subcards)
  local targets = reply.targets or {}
  local to = #targets == 1 and room:getPlayerById(targets[1])
  if not to or player.dead or player:isRemoved() or not skill:targetFilter(player, to, {}, ids)
    or not skill:isEffectable(player) or not (player:hasSkill(name) or player:isFakeSkill(name))
    or not skill:canUse(player) or #ids < skill:getMinCardNum(player) or not ownsDistinct(player, ids) then return end
  local CardSkills = require "packages.qiao.pkg.qiao_mode.rules.general_card_skills"
  local deputy = CardSkills.revealPosition(player, name)
  if deputy == nil or player:prohibitReveal(deputy) then return end
  player:revealBySkillName(name)
  if player.kingdom == "unknown" or not player:hasSkill(name) or player:isRemoved()
    or to.dead or to:isRemoved() or not ownsDistinct(player, ids) then return end
  local required = skill:getMinCardNum(player)
  if #ids < required then
    local remaining = table.filter(player:getCardIds("he"), function(id) return not table.contains(ids, id) end)
    local missing = required - #ids
    if #remaining < missing then return end
    local extra = room:askToCards(player, {skill_name = name, min_num = missing, max_num = #remaining,
      include_equip = true, pattern = tostring(Exppattern{id = remaining}), cancelable = true,
      prompt = "#qiao_mizhao-add:::" .. missing})
    if #extra < missing then return end
    table.insertTable(ids, extra)
  end
  if not ownsDistinct(player, ids) then return end
  local confirmed = table.simpleClone(reply)
  confirmed.card = table.simpleClone(reply.card)
  confirmed.card.subcards = ids
  data.handle(room, player, confirmed)
end

return Confirm
