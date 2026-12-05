-- HAN029 吴匡 · 卫宫
-- 与你势力相同的角色受到【杀】的伤害后，与你势力相同的角色均可以将X张牌当【杀】对来源使用
-- （X为本回合置入弃牌堆的类别数），直到来源以此法受到伤害。
local H = require "packages.hegemony.util"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__skill_han029_1",
}
skill.qiaoImplemented = true

local function sameKingdomOrSelf(player, other)
  return other == player or H.compareKingdomWith(player, other)
end

local function hasEligibleAlly(room, player, source, x)
  if x <= 0 or source == nil or not SP.present(source) then return false end
  local probe = Fk:cloneCard("qiao__slash")
  probe.skillName = skill.name
  for _, p in ipairs(room:getPresentPlayers()) do
    if p ~= source and sameKingdomOrSelf(player, p)
      and #p:getCardIds("he") >= x
      and not p:isProhibited(source, probe) then
      return true
    end
  end
  return false
end

skill:addEffect(fk.Damaged, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    if not SP.present(player) or not player:hasSkill(skill.name) then return false end
    if target == nil or data == nil or (data.damage or 0) <= 0 then return false end
    if not (data.card and data.card.trueName == "slash") then return false end
    if not (data.from and SP.present(data.from)) then return false end
    if not sameKingdomOrSelf(player, target) then return false end
    local x = SP.discardTypesCount(player.room)
    return hasEligibleAlly(player.room, player, data.from, x)
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#qiao__skill_han029_1-invoke:" .. data.from.id,
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local source = data.from
    if not SP.present(source) then return end
    local allies = {}
    for _, p in ipairs(room:getPresentPlayers()) do
      if p ~= source and sameKingdomOrSelf(player, p) then
        table.insert(allies, p)
      end
    end
    room:sortByAction(allies)
    for _, ally in ipairs(allies) do
      if not SP.present(source) then break end
      if SP.present(ally) then
        local x = SP.discardTypesCount(room)
        if x > 0 and #ally:getCardIds("he") >= x then
          local probe = Fk:cloneCard("qiao__slash")
          probe.skillName = skill.name
          if not ally:isProhibited(source, probe) then
            local picked = room:askToCards(ally, {
              min_num = x,
              max_num = x,
              include_equip = true,
              pattern = ".",
              skill_name = skill.name,
              cancelable = true,
              prompt = "#qiao__skill_han029_1-use:" .. source.id .. "::" .. x,
            })
            if picked and #picked == x then
              local slash = Fk:cloneCard("qiao__slash")
              slash:addSubcards(picked)
              slash.skillName = skill.name
              if not ally:prohibitUse(slash) and not ally:isProhibited(source, slash) then
                local use = {
                  from = ally,
                  tos = { source },
                  card = slash,
                  extraUse = true,
                }
                room:useCard(use)
                if use.damageDealt and (use.damageDealt[source] or 0) > 0 then
                  break
                end
              end
            end
          end
        end
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#qiao__skill_han029_1-invoke"] = "卫宫：令与你势力相同的角色依次可将X张牌当【杀】对 %src 使用",
  ["#qiao__skill_han029_1-use"] = "卫宫：你可以将 %arg 张牌当【杀】对 %src 使用",
}

return skill
