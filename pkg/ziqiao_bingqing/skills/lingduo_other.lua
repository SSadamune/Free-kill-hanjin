local Shi = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.shi"
local Exchange = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.general_exchange"
local Wei = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.zhen_shi_lord_wei"
local Damage = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_adaptation"
local Targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local Slots = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.data.slots"

local skill = fk.CreateSkill { name = "ziqiao__lingduo_other&" }
skill.ziqiaoImplemented = true
local source = "ziqiao__skill_jin040_2"
local simazhong = "ziqiao_heg__jin040"

-- 客户端只读取明置牌名和已同步的〖建安〗绑定位置；实际交换再由 Exchange.validate 核验。
local function canExchangeCard(player, required)
  local bound = player:getTableMark(Wei.TEMP)
  for _, deputy in ipairs({false, true}) do
    local name = Exchange.publicGeneral(player, deputy)
    if Exchange.isRevealed(player, deputy) and (not required or name == required)
      and not Exchange.isLordGeneral(name) and not Exchange.isWildGeneral(name)
      and not (bound.isDeputy == deputy and bound.general == name) then
      return true
    end
  end
  return false
end

local function canInitiate(player)
  return Shi.present(player) and player.phase == Player.Play and Fk:currentRoom().current == player
    and player:getMark("ziqiao_lingduo_damage-phase") > 0 and canExchangeCard(player)
end

local function canReceiveFrom(player, owner)
  return owner ~= player and Shi.present(owner) and Shi.allies(player, owner)
    and owner:hasShownSkill(source) and canExchangeCard(owner, simazhong)
end

local function damageMaterials(player)
  local ids = player:getHandlyIds()
  table.insertTableIfNeed(ids, player:getCardIds("e"))
  return table.filter(ids, function(id)
    return Damage.isDamageCard(Fk:getCardById(id))
  end)
end

local function offerDamageCard(room, player)
  local materials = damageMaterials(player)
  if #materials == 0 then return end

  -- 势力装备替换不改变伤害牌的牌位。使用正式初始牌位，保留各属性【杀】的独立牌名。
  local names = {}
  for _, slot in ipairs(Slots.base) do
    if Damage.isDamageCard(Fk.all_card_types[slot.card]) then table.insertIfNeed(names, slot.card) end
  end
  if #names == 0 then return end
  local use = Targets.selectVirtualCard(room, player, {
    name = names, skill_name = source, prompt = "#ziqiao-lingduo-use", cancelable = true,
    card_filter = { cards = materials, n = 1 },
  })
  if not use then return end
  local ids = use.card.subcards
  if not table.contains(names, use.card.name) or #ids ~= 1 or not table.contains(materials, ids[1])
    or not table.contains(damageMaterials(player), ids[1]) then
    Targets.releaseToken(room, use)
    return
  end
  room:useCard(use)
end

skill:addEffect("active", {
  anim_type = "special", prompt = "#ziqiao-lingduo-exchange",
  card_num = 0, target_num = 1, card_filter = Util.FalseFunc,
  can_use = function(self, player)
    return canInitiate(player) and table.find(Fk:currentRoom():getPresentPlayers(), function(owner)
      return canReceiveFrom(player, owner)
    end) ~= nil
  end,
  target_filter = function(self, player, to, selected)
    return #selected == 0 and canInitiate(player) and canReceiveFrom(player, to)
  end,
  on_use = function(self, room, effect)
    local player, owner = effect.from, effect.tos[1]
    if not owner or not canInitiate(player) or not canReceiveFrom(player, owner) then return end
    local pairs = Shi.pairs(room, player, owner, nil, simazhong)
    if Shi.exchange(room, player, pairs, source, true) and Shi.present(player) then
      offerDamageCard(room, player)
    end
  end,
})

Fk:loadTranslationTable {
  [skill.name] = "凌夺",
  [":" .. skill.name] = "出牌阶段，若你于此阶段已造成过伤害，你可以用一个武将交换同势力其他角色的司马衷，然后你可以将一张伤害牌当任意一种伤害牌使用。",
  ["#ziqiao-lingduo-exchange"] = "凌夺：选择一名同势力角色，用你的一张明置武将牌交换其明置的司马衷，然后你可以将一张伤害牌当任意一种伤害牌使用",
  ["#ziqiao-lingduo-use"] = "凌夺：你可以选择一张伤害牌，将其当所选伤害牌使用；取消则保留此次交换",
}
return skill
