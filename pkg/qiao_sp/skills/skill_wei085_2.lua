-- WEI085 田豫 · 圆阵
-- 阵法技，你队列的角色使用【闪】后，其于此队列逆时针座次最近的角色可以将一张装备牌当【杀】对当前回合角色使用。
local H = require "packages.hegemony.util"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__skill_wei085_2",
}
skill.qiaoImplemented = true

--- 返回角色在其所在队列内按逆时针座次（行动顺序 getNextAlive）最近的另一名队列成员。
local function nextInFormation(owner, actor)
  local others = H.getFormationRelation(owner)
  if #others == 0 then return nil end
  local members = table.simpleClone(others)
  table.insert(members, owner)
  local cur = actor:getNextAlive(false)
  while cur ~= nil and cur ~= actor do
    if table.contains(members, cur) then
      return cur
    end
    cur = cur:getNextAlive(false)
  end
  return nil
end

--- 返回角色可用于将装备牌当【杀】对 victim 使用的合法装备牌 ID。
local function legalEquipSlashCards(responder, victim)
  if responder == nil or victim == nil or responder == victim then return {} end
  if not SP.present(responder) or not SP.present(victim) then return {} end
  local ids = {}
  for _, id in ipairs(responder:getCardIds("he")) do
    local c = Fk:getCardById(id)
    if c and c.type == Card.TypeEquip then
      local slash = Fk:cloneCard("qiao__slash")
      slash:addSubcard(id)
      slash.skillName = skill.name
      if not responder:prohibitUse(slash)
        and responder:canUseTo(slash, victim, { bypass_times = true }) then
        table.insert(ids, id)
      end
    end
  end
  return ids
end

skill:addEffect(fk.CardUseFinished, {
  global = true,
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if target == nil or data == nil or data.card == nil or data.card.trueName ~= "jink" then
      return false
    end
    if not SP.present(player) or not player:hasShownSkill(skill.name) then return false end
    if not H.inFormationRelation(player, target) then return false end
    local victim = player.room.current
    if not SP.present(victim) then return false end
    local responder = nextInFormation(player, target)
    if not responder or responder == victim then return false end
    return #legalEquipSlashCards(responder, victim) > 0
  end,
  on_cost = function(self, event, target, player, data)
    local room = player.room
    local victim = room.current
    local responder = nextInFormation(player, target)
    local legal = legalEquipSlashCards(responder, victim)
    if #legal == 0 then return false end
    local picked = room:askToCards(responder, {
      min_num = 1,
      max_num = 1,
      include_equip = true,
      pattern = tostring(Exppattern { id = legal }),
      skill_name = skill.name,
      cancelable = true,
      prompt = "#qiao__skill_wei085_2-slash:" .. victim.id,
    })
    if picked and #picked == 1 and table.contains(legal, picked[1]) then
      event:setCostData(self, { responder = responder, victim = victim, cardId = picked[1] })
      return true
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local cost = event:getCostData(self) or {}
    local responder, victim, cid = cost.responder, cost.victim, cost.cardId
    if not SP.present(responder) or not SP.present(victim) or not cid then return end
    if not table.contains(responder:getCardIds("he"), cid) then return end
    local slash = Fk:cloneCard("qiao__slash")
    slash:addSubcard(cid)
    slash.skillName = skill.name
    if responder:prohibitUse(slash)
      or not responder:canUseTo(slash, victim, { bypass_times = true }) then
      return
    end
    room:useCard {
      from = responder,
      tos = { victim },
      card = slash,
      extraUse = true,
    }
  end,
})

Fk:loadTranslationTable {
  ["#qiao__skill_wei085_2-slash"] = "圆阵：你可以将一张装备牌当【杀】对 %src 使用",
}

return skill
