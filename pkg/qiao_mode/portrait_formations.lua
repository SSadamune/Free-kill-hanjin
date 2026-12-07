local H = require "packages.hegemony.util"
local Present = require("packages.qiao.pkg.qiao_mode.rules.removed_targets").isPresent

local M = {}
local fengyang = "qiao__skill_wu086_2"
local huyi = "qiao__skill_han014_2"
local dizai = "qiao__skill_weihan088_2"
local yanhang = "qiao__skill_qunhan026_2"
local watched = {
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

local function shown(player, name)
  local skill = Fk.skills[name]
  return player:hasShownSkill(name) and (not skill or skill:isEffectable(player))
end

local function seat(player)
  return Fk:translate("seat#" .. player.seat)
end

function M.append(states, player, append)
  local room = Fk:currentRoom()
  if not room or not Present(player) then return end
  local players = room:getPresentPlayers()
  local wind = {}
  local windAvailable = false
  local hasTianfu = false
  for _, owner in ipairs(players) do
    local source = seat(owner)
    if not hasTianfu and Present(room.current) and owner:hasShownSkill("qiao__skill_shu012_2")
      and H.inFormationRelation(owner, room.current) then
      append(states, "qiao_tianfu_status", "qiao__skill_shu012_2",
        ("当前回合角色处于%s的〖天覆〗队列中，所有角色攻击范围+2。"):format(source), "+2")
      hasTianfu = true
    end
    if shown(owner, "qiao__skill_wu017_2") and H.inSiegeRelation(owner, owner, player) then
      append(states, "qiao_niaoxiang_" .. owner.id, "qiao__skill_wu017_2",
        ("因%s的〖鸟翔〗，你抵消围攻角色使用的【杀】时需多一张【闪】。"):format(source), "闪+1")
    end
    if H.inFormationRelation(owner, player) then
      if shown(owner, fengyang) then
        local available = {}
        local used = {}
        local spent = owner:getTableMark("qiao_fengyang-turn")
        for _, other in ipairs(players) do
          if H.compareKingdomWith(other, owner, true) then
            table.insert(table.contains(spent, other.id) and used or available, seat(other))
          end
        end
        windAvailable = windAvailable or #available > 0
        table.insert(wind, ("%s的风扬。可防：%s。已防：%s。"):format(source,
          #available > 0 and table.concat(available, "、") or "无",
          #used > 0 and table.concat(used, "、") or "无"))
      end
      if shown(owner, dizai) and owner:getMark(dizai .. "-turn") == 0 then
        append(states, "qiao_dizai_" .. owner.id, dizai,
          ("与%s同队列。本回合可触发一次，队列中的其他角色可将你受到的伤害转移给自己。"):format(source))
      end
      if shown(owner, yanhang) then
        local slash = owner:getMark(yanhang .. "slash-turn") == 0
        local jink = owner:getMark(yanhang .. "jink-turn") == 0
        if slash or jink then
          append(states, "qiao_yanhang_" .. owner.id, yanhang,
            ("与%s同队列。本回合取得可触发类别的牌后，可展示并交给另一名队列成员，然后摸一张牌。杀：%s。闪：%s。")
              :format(source, slash and "可触发" or "已用", jink and "可触发" or "已用"),
            slash and (jink and "杀／闪" or "杀") or "闪")
        end
      end
      if shown(owner, "qiao__skill_wei018_2") then
        append(states, "qiao_heyi_" .. owner.id, "qiao__skill_wei018_2",
          ("与%s同队列，拥有其〖鹤翼〗授予的〖飞影〗。"):format(source))
      end
      if shown(owner, "qiao__skill_wei085_2") and Present(room.current) then
        append(states, "qiao_yuanzhen_" .. owner.id, "qiao__skill_wei085_2",
          ("与%s同队列。队列成员使用【闪】后，队列中逆时针最近的另一名角色可以将装备牌当【杀】对当前回合角色使用。")
            :format(source))
      end
      if shown(owner, "qiao__skill_qun063_2") then
        local size = #H.getFormationRelation(owner) + 1
        append(states, "qiao_shuairan_" .. owner.id, "qiao__skill_qun063_2",
          ("与%s同队列，现有%d人。队列人数增加时，当前成员各摸一张牌。人数减少时，各回复1点体力。")
            :format(source, size), tostring(size))
      end
    end
  end

  if #wind > 0 then
    append(states, "qiao_fengyang", fengyang,
      "其他势力角色本回合首次弃置或获得本队列角色装备区里的牌时，防止之。\n" .. table.concat(wind, "\n"),
      not windAvailable and "已用" or nil)
  end

  local targets, directions = {}, {}
  local canHuyi = shown(player, huyi) and player:getMark("qiao_huyi_used-turn") == 0
  local canZhuixing = shown(player, "qiao__skill_jin023_2")
  for _, other in ipairs(players) do
    if other ~= player then
      if (canHuyi or canZhuixing) and H.inSiegeRelation(player, player, other) then
        if canHuyi then table.insert(targets, seat(other)) end
        if canZhuixing then table.insert(directions, seat(other) .. "对你使用【杀】的伤害−1。") end
      end
      if canZhuixing and H.inSiegeRelation(other, other, player) then
        table.insert(directions, "你对" .. seat(other) .. "使用【杀】的伤害+1。")
      end
    end
  end
  if #targets > 0 then
    append(states, "qiao_huyi_status", huyi,
      "同一围攻中的另一名围攻者对" .. table.concat(targets, "、")
        .. "使用【杀】后，你可以对该角色使用一张【杀】。本回合限一次。")
  end
  if #directions > 0 then
    append(states, "qiao_zhuixing_status", "qiao__skill_jin023_2", table.concat(directions, "\n"))
  end
end

return M
