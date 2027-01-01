-- JIN016 张华 · 复礼
--
-- 同势力角色摸牌阶段，其可以多摸一张；摸牌完成后展示一张自己的手牌，令其本回合
-- 不能使用或打出该花色的牌（不限手牌），并将该牌交给张华。每份承诺按“本次摸牌
-- + 来源张华”保存到房间列表，由独立房间规则在 AfterDrawNCards 逐份兑现；即使
-- 多摸后张华失去复礼，已承诺的后续仍执行。无手牌时明确清理，不漏到以后。
local DrawCount = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.draw_count_status"
local RULE_SKILL = "ziqiao__jin_sources_rule"
local B = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_basic"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin016_1",
}
skill.ziqiaoImplemented = true

local function ensureRule(room)
  if room == nil or room:hasSkill(RULE_SKILL) then return end
  local rule = Fk.skills[RULE_SKILL]
  if rule ~= nil then room:addSkill(rule) end
end

-- 摸牌者发动，张华只提供技能并收牌。按来源分别询问，拒绝一份不影响其他来源。
local function pendingOwners(self, event, drawer)
  local asked = event:getSkillData(self, "asked") or {}
  return table.filter(drawer.room:getPresentPlayers(), function(owner)
    return not asked[owner.id] and owner:hasSkill(skill.name)
      and (owner == drawer or owner:hasShownSkill(skill.name))
      and B.sameKingdom(drawer, owner)
  end)
end

skill:addEffect(fk.DrawNCards, {
  global = true,
  trigger_times = function(self, event, target, player, data)
    if target ~= player or player.dead or player:isRemoved() or player.kingdom == "unknown"
      or not data or data.n == nil then return 0 end
    return #pendingOwners(self, event, player) + (event.invoked_times[self.name] or 0)
  end,
  on_cost = function(self, event, target, player)
    local owners = pendingOwners(self, event, player)
    player.room:sortByAction(owners)
    local asked = event:getSkillData(self, "asked") or {}
    event:setSkillData(self, "asked", asked)
    for _, owner in ipairs(owners) do
      asked[owner.id] = true
      if player.room:askToSkillInvoke(player, {
        skill_name = skill.name,
        prompt = "#ziqiao__skill_jin016_1-invoke:" .. owner.id,
      }) then
        event:setCostData(self, { ziqiaoOwner = owner.id })
        return true
      end
    end
    return false
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    DrawCount.set(target, data, skill.name, data.n + 1)
    ensureRule(room)
    local list = room:getTag("ziqiao_jin016_1_promises") or {}
    table.insert(list, { target = target.id, source = event:getCostData(self).ziqiaoOwner })
    room:setTag("ziqiao_jin016_1_promises", list)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__skill_jin016_1"] = "复礼",
  ["#ziqiao__skill_jin016_1-invoke"] = "复礼：你可以多摸一张，然后展示一张手牌并交给张华",
  ["#ziqiao__skill_jin016_1-card"] = "复礼：选择展示并交给张华的一张手牌",
}

return skill
