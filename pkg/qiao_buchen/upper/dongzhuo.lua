local H = require "packages.hegemony.util"
local Exchange = require "packages.qiao.pkg.qiao_mode.rules.general_exchange"
local C = require "packages.qiao.pkg.qiao_mode.rules.card_use_targets"

local Discard = require "packages.qiao.pkg.qiao_mode.rules.discard_payment"
local Qun = require "packages.qiao.pkg.qiao_buchen.upper.qizhen"

local M = {
  source = Qun.source,
  entry = "qiao__mojun_xijieling",
  pile = Qun.pile,
  used = "qiao_mojun_used",
  owner = Qun.owner,
  assets = Qun.assets,
  install = Discard.install,
  discardableCards = Discard.discardableCards,
  discardableCount = Discard.discardableCount,
  discardSkillPile = Discard.discardSkillPile,
}

function M.options(lord)
  return table.filter(
    { "qiao__mojun_fencheng", "qiao__mojun_luanwu" },
    function(option) return not table.contains(lord:getTableMark(M.used), option) end
  )
end

function M.canSacrifice(p)
  local name = Exchange.actualGeneral(p, true)
  return type(name) == "string" and name ~= "" and not Exchange.isSoldier(name)
end

function M.sync(room)
  M.install(room)
  for _, to in ipairs(room.players) do
    local desired = M.owner(to) ~= nil
    local present = to:hasSkill(M.entry, true, true)
    if desired and not present then
      room:handleAddLoseSkills(to, M.entry, nil, false, true)
    elseif not desired and present then
      room:handleAddLoseSkills(to, "-" .. M.entry, nil, false, true)
    end
  end
end

function M.resolve(p, choice)
  local room = p.room
  local targets = table.filter(room:getPresentPlayers(), function(to) return to ~= p end)
  room:sortByAction(targets)
  local last = 0
  for _, to in ipairs(targets) do
    if not to.dead and not to:isRemoved() then
      if choice == "qiao__mojun_fencheng" then
        local payment = {min_num = last + 1, discard_mode = "cost", include_equip = true,
          skill_name = choice, cancelable = true, prompt = "#qiao_mojun-burn:::" .. (last + 1)}
        local plan = Discard.check(to, payment)
        -- 消耗成立只看是否选出合法牌并实际执行弃置；下家的门槛只按真正进入
        -- 弃牌堆的张数。势力锦囊被移出游戏时支付仍成立，但不抬高门槛。
        local paid, moved = false, 0
        payment.max_num = plan.limits.max
        local request = table.simpleClone(payment)
        request.skip = true
        local ids = plan.executable and room:askToDiscard(to, request) or {}
        if #ids > 0 and Discard.canPay(to, ids, payment) then
          paid = true
          moved = Discard.discardForCost(to, ids, payment)
        end
        last = moved
        if not paid then
          room:damage { from = p, to = to, damage = 2, damageType = fk.FireDamage, skillName = choice }
        end
      else
        local others = table.filter(room:getPresentPlayers(), function(other) return other ~= to end)
        local nearest = math.huge
        for _, other in ipairs(others) do
          nearest = math.min(nearest, to:distanceTo(other))
        end
        local ids = table.map(
          table.filter(others, function(other) return to:distanceTo(other) == nearest end),
          function(other) return other.id end
        )
        local use = #ids > 0
          and C.askToUseCard(
            room,
            to,
            {
              names = C.concreteNames("slash"),
              pattern = "slash",
              skill_name = choice,
              policy = C.bypassDistance(),
              extra_data = { exclusive_targets = ids },
              cancelable = true,
              prompt = "#qiao_mojun-chaos",
            }
          )
        if use then
          room:useCard(use)
        else
          room:loseHp(to, 1, choice)
        end
      end
    end
  end
end

function M.attached(name, text)
  local skill = fk.CreateSkill { name = name, tags = { Skill.Limited } }
  skill.qiaoImplemented = true
  skill:addEffect("active", {
    card_num = 0, target_num = 0,
    prompt = "#" .. name .. "-activate",
    can_use = function(self, p) return p:usedSkillTimes(name, Player.HistoryGame) == 0 end,
    on_use = function(self, room, effect) M.resolve(effect.from, name) end,
  })
  Fk:loadTranslationTable { [":" .. name] = text }
  return skill
end

return M
