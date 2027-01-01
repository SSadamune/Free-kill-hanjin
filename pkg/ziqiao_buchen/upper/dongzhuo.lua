local H = require "packages.hegemony.util"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local C = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"

local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local Qun = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.qizhen"

local M = {
  source = Qun.source,
  entry = "ziqiao__mojun_xijieling",
  pile = Qun.pile,
  used = "ziqiao_mojun_used",
  owner = Qun.owner,
  assets = Qun.assets,
  install = Discard.install,
  discardableCards = Discard.discardableCards,
  discardableCount = Discard.discardableCount,
  discardSkillPile = Discard.discardSkillPile,
}

function M.options(lord)
  return table.filter(
    { "ziqiao__mojun_fencheng", "ziqiao__mojun_luanwu" },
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
      if choice == "ziqiao__mojun_fencheng" then
        local payment = {min_num = last + 1, discard_mode = "cost", include_equip = true, skip = true,
          skill_name = choice, cancelable = true, prompt = "#ziqiao_mojun-burn:::" .. (last + 1)}
        local plan = Discard.check(to, payment)
        local ids = {}
        if plan.executable then
          payment.max_num = plan.limits.max
          ids = room:askToDiscard(to, payment)
        end
        -- 执行弃置即免伤，只有未被防止的牌计入下家的门槛。
        last = Discard.discardAndCount(to, ids, choice)
        if #ids == 0 then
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
              prompt = "#ziqiao_mojun-chaos",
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
  skill.ziqiaoImplemented = true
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
