local H = require "packages.hegemony.util"
local Present = require("packages.qiao.pkg.qiao_mode.rules.removed_targets").isPresent
local shown = require("packages.qiao.pkg.qiao_mode.rules.public_skills").isShown
local ArraySummon = require "packages.qiao.pkg.qiao_mode.rules.array_summon"
local Lower = require "packages.qiao.pkg.qiao_buchen.lower.util"

local M = {}
local fengyang = "qiao__skill_wu086_2"
local huyi = "qiao__skill_han014_2"
local dizai = "qiao__skill_weihan088_2"
local yanhang = "qiao__skill_qunhan026_2"
local yingshou = "qiao__skill_shuhan077_2"
local watched = {
  qiao_yingshou_in_array = true,
  ["qiao_array_summon_sources"] = true,
  ["qiao_fengyang-turn"] = true,
  ["qiao_huyi_used-turn"] = true,
  [dizai .. "-turn"] = true,
  [yanhang .. "slash-turn"] = true,
  [yanhang .. "jink-turn"] = true,
}

function M.watches(mark)
  return watched[mark] == true
end

function M.watchesSkill(name)
  return name == yingshou or ArraySummon.watchesSkill(name)
end

local Text = require "packages.qiao.pkg.qiao_mode.portrait_text"
local SP = require "packages.qiao.pkg.qiao_sp.common"

function M.append(states, player, append)
  local room = Fk:currentRoom()
  if not room or not Present(player) then return end
  -- StartGame can render portraits before ArrangeSeats links the full roster.
  if not table.every(room.players, function(p) return p.next ~= nil end) then return end
  local players = room:getPresentPlayers()
  local wind = {}
  local windAvailable = false
  local hasTianfu = false
  for _, owner in ipairs(players) do
    if shown(owner, yingshou) then
      if Lower.yingshouDraw(owner, player, players) then
        append(states, "qiao_yingshou_" .. owner.id, yingshou,
          "受" .. Text.seat(owner) .. "的〖应绶〗影响，每回合使用首张【杀】时摸一张牌。", "摸1")
      elseif owner == player then
        append(states, "qiao_yingshou_" .. owner.id, yingshou,
          "未处于阵法，红桃锦囊牌只能当【杀】使用。", "♥锦囊当杀")
      end
    end
    if not hasTianfu and shown(owner, "qiao__skill_shu012_2") and Present(room.current)
      and H.inFormationRelation(owner, room.current) then
      append(states, "qiao_tianfu_status", "qiao__skill_shu012_2",
        "此队列中的角色的回合内，所有角色的攻击范围+2。")
      hasTianfu = true
    end
    if shown(owner, "qiao__skill_wu017_2") and H.inSiegeRelation(owner, owner, player) then
      append(states, "qiao_niaoxiang_" .. owner.id, "qiao__skill_wu017_2",
        "此围攻关系中的被围攻角色需多一张【闪】才能抵消围攻角色的【杀】。")
    end
    local hasFengyang = shown(owner, fengyang)
    local hasDizai = shown(owner, dizai) and owner:getMark(dizai .. "-turn") == 0
    local hasYanhang = shown(owner, yanhang)
    local hasHeyi = shown(owner, "qiao__skill_wei018_2")
    local hasYuanzhen = shown(owner, "qiao__skill_wei085_2")
    local hasShuairan = shown(owner, "qiao__skill_qun063_2")
    if (hasFengyang or hasDizai or hasYanhang or hasHeyi or hasYuanzhen or hasShuairan)
      and H.inFormationRelation(owner, player) then
      if hasFengyang then
        local available, used = 0, 0
        local spent = owner:getTableMark("qiao_fengyang-turn")
        for _, other in ipairs(players) do
          if H.compareKingdomWith(other, owner, true) then
            if table.contains(spent, other.id) then used = used + 1 else available = available + 1 end
          end
        end
        windAvailable = windAvailable or available > 0
        table.insert(wind, ("本回合可防：%d名其他势力角色。已防：%d名其他势力角色。"):format(available, used))
      end
      if hasDizai then
        append(states, "qiao_dizai_" .. owner.id, dizai,
          "每回合限一次，此队列中的角色受到伤害时，此队列的其余角色可以将此伤害转移给自己。")
      end
      if hasYanhang then
        local slash = owner:getMark(yanhang .. "slash-turn") == 0
        local jink = owner:getMark(yanhang .. "jink-turn") == 0
        if slash or jink then
          append(states, "qiao_yanhang_" .. owner.id, yanhang,
            "此队列中的角色获得【杀】或【闪】后，其可以展示此牌并交给此队列的另一名角色，然后摸一张牌。")
          Text.addTriggerProgress(states[#states], { { "【杀】：", slash }, { "【闪】：", jink } })
        end
      end
      if hasHeyi then
        append(states, "qiao_heyi_" .. owner.id, "qiao__skill_wei018_2",
          "此队列中的角色拥有〖飞影〗。")
      end
      if hasYuanzhen and Present(room.current) then
        local eligible = table.find(players, function(actor)
          if H.inFormationRelation(owner, actor) then
            local nextMember = SP.nextInFormation(owner, actor)
            return nextMember and nextMember ~= room.current
          end
        end)
        if eligible then
          append(states, "qiao_yuanzhen_" .. owner.id, "qiao__skill_wei085_2",
            "此队列中的角色使用【闪】后，其于此队列逆时针座次最近的角色可以将一张装备牌当【杀】对当前回合角色使用。")
        end
      end
      if hasShuairan then
        local size = #H.getFormationRelation(owner) + 1
        append(states, "qiao_shuairan_" .. owner.id, "qiao__skill_qun063_2",
          ("此队列现有%d名角色。角色数增加后，当前队列的角色各摸一张牌。角色数减少后，当前队列的角色各回复1点体力。")
            :format(size), tostring(size))
      end
    end
  end

  if #wind > 0 then
    append(states, "qiao_fengyang", fengyang,
      "其他势力角色每回合首次弃置或获得此队列中的角色装备区里的牌时，防止之。\n" .. table.concat(wind, "\n"),
      not windAvailable and "已用" or nil)
  end

  local huyiActive, attacking, besieged = false, false, false
  local canHuyi = shown(player, huyi) and not table.find(room.players, function(p)
    return p:getMark("qiao_huyi_used-turn") ~= 0
  end)
  local canZhuixing = shown(player, "qiao__skill_jin023_2")
  for _, other in ipairs(players) do
    if other ~= player then
      if (canHuyi or canZhuixing) and H.inSiegeRelation(player, player, other) then
        huyiActive = huyiActive or (canHuyi and table.find(players, function(ally)
          return ally ~= player and H.inSiegeRelation(player, ally, other)
        end) ~= nil)
        attacking = canZhuixing
      end
      if canZhuixing and H.inSiegeRelation(other, other, player) then
        besieged = true
      end
    end
  end
  if huyiActive then
    append(states, "qiao_huyi_status", huyi,
      "每回合限一次，此围攻关系中的围攻角色对被围攻角色使用【杀】后，另一名围攻角色可以对被围攻角色使用一张【杀】。")
  end
  local directions = {}
  if attacking then
    table.insert(directions, "作为围攻角色时，此围攻关系中的被围攻角色对其使用【杀】的伤害−1。")
  end
  if besieged then
    table.insert(directions, "作为被围攻角色时，其对此围攻关系中的围攻角色使用【杀】的伤害+1。")
  end
  if attacking or besieged then
    append(states, "qiao_zhuixing_status", "qiao__skill_jin023_2", table.concat(directions, "\n"))
  end
end

return M
