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

local Text = require "packages.qiao.pkg.qiao_mode.portrait_text"
local seat = Text.seat
local SP = require "packages.qiao.pkg.qiao_sp.common"

function M.append(states, player, append)
  local room = Fk:currentRoom()
  if not room or not Present(player) then return end
  local players = room:getPresentPlayers()
  local holder = seat(player)
  local wind = {}
  local windAvailable = false
  local hasTianfu = false
  for _, owner in ipairs(players) do
    local source = seat(owner)
    if not hasTianfu and Present(room.current) and owner:hasShownSkill("qiao__skill_shu012_2")
      and H.inFormationRelation(owner, room.current) then
      append(states, "qiao_tianfu_status", "qiao__skill_shu012_2",
        "所有角色攻击范围+2。")
      hasTianfu = true
    end
    if shown(owner, "qiao__skill_wu017_2") and H.inSiegeRelation(owner, owner, player) then
      local attackers = table.filter(players, function(other) return H.inSiegeRelation(owner, other, player) end)
      append(states, "qiao_niaoxiang_" .. owner.id, "qiao__skill_wu017_2",
        ("%s抵消%s使用的【杀】需多一张【闪】。"):format(holder, Text.seats(attackers)))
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
        table.insert(wind, ("%s的〖风扬〗。可防：%s。已防：%s。"):format(source,
          #available > 0 and table.concat(available, "、") or "无",
          #used > 0 and table.concat(used, "、") or "无"))
      end
      if shown(owner, dizai) and owner:getMark(dizai .. "-turn") == 0 then
        local others = Text.seats(H.getFormationRelation(player))
        append(states, "qiao_dizai_" .. owner.id, dizai,
          ("%s受到伤害时，%s中的一人可以代为承受。每回合限一次。"):format(holder, others))
      end
      if shown(owner, yanhang) then
        local slash = owner:getMark(yanhang .. "slash-turn") == 0
        local jink = owner:getMark(yanhang .. "jink-turn") == 0
        if slash or jink then
          local members = Text.seats(H.getFormationRelation(player))
          append(states, "qiao_yanhang_" .. owner.id, yanhang,
            ("%s获得【杀】或【闪】后，可展示并交给%s中的一人，然后摸一张牌。【杀】：%s。【闪】：%s。")
              :format(holder, members, slash and "可触发" or "已用", jink and "可触发" or "已用"),
            slash and (jink and "杀／闪" or "杀") or "闪")
        end
      end
      if shown(owner, "qiao__skill_wei018_2") then
        append(states, "qiao_heyi_" .. owner.id, "qiao__skill_wei018_2",
          "拥有〖飞影〗。")
      end
      if shown(owner, "qiao__skill_wei085_2") and Present(room.current) then
        local details = {}
        for _, actor in ipairs(players) do
          if H.inFormationRelation(owner, actor) then
            local nextMember = SP.nextInFormation(owner, actor)
            if nextMember and nextMember ~= room.current then
              table.insert(details, ("%s使用【闪】后，%s可以将一张装备牌当【杀】对%s使用。"):format(seat(actor), seat(nextMember), seat(room.current)))
            end
          end
        end
        if #details > 0 then append(states, "qiao_yuanzhen_" .. owner.id, "qiao__skill_wei085_2", table.concat(details, "\n")) end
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
      "防止其他势力角色每回合首次弃置或获得队列成员装备区里的牌。\n" .. table.concat(wind, "\n"),
      not windAvailable and "已用" or nil)
  end

  local targets, directions = {}, {}
  local canHuyi = shown(player, huyi) and player:getMark("qiao_huyi_used-turn") == 0
  local canZhuixing = shown(player, "qiao__skill_jin023_2")
  for _, other in ipairs(players) do
    if other ~= player then
      if (canHuyi or canZhuixing) and H.inSiegeRelation(player, player, other) then
        if canHuyi then
          for _, ally in ipairs(players) do
            if ally ~= player and H.inSiegeRelation(player, ally, other) then
              table.insert(targets, ("%s对%s使用【杀】后，%s可以对%s使用一张【杀】。"):format(seat(ally), seat(other), holder, seat(other)))
            end
          end
        end
        if canZhuixing then table.insert(directions, seat(other) .. "对" .. holder .. "使用【杀】的伤害−1。") end
      end
      if canZhuixing and H.inSiegeRelation(other, other, player) then
        table.insert(directions, holder .. "对" .. seat(other) .. "使用【杀】的伤害+1。")
      end
    end
  end
  if #targets > 0 then
    append(states, "qiao_huyi_status", huyi,
      table.concat(targets, "\n") .. "\n每回合限一次。")
  end
  if #directions > 0 then
    append(states, "qiao_zhuixing_status", "qiao__skill_jin023_2", table.concat(directions, "\n"))
  end
end

return M
