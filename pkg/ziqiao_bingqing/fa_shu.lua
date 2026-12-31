local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local H = require "packages.hegemony.util"
local Grants = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_lord_grants"
local M = {
  yanxi = "ziqiao__skill_em_shu013_1",
  zhanjue = "ziqiao__zhanjue",
  companion = "@!!companion",
}

function M.hasReceived(player)
  return player.tag.ziqiao_fa_companion_received == true or player:getMark("ziqiao_ascension_companion") > 0
    or player:getMark(M.companion) > 0
end

function M.shuBonus(player)
  if player.kingdom ~= "shu" or player.dead or player:isRemoved() then return false end
  return table.find(Fk:currentRoom():getPresentPlayers(), function(p) return PublicSkills.isShown(p, M.yanxi) end) ~= nil
end

function M.offerKeepShu(room, victim, player, hadFlag)
  if player.dead or player:isRemoved() or not (hadFlag or victim:hasShownSkill(M.yanxi, false, true)) then return false end
  if not room:askToSkillInvoke(player, { skill_name = M.yanxi, prompt = "#ziqiao-yanxi-keep" }) then return false end
  room:loseHp(player, 1, M.yanxi)
  if not player.dead then Grants.attach(room, player, M.zhanjue, Grants.source, "ziqiao__xutong_fuchenzhao", victim) end
  return true
end

function M.companionRecipients(room)
  return table.filter(room:getPresentPlayers(), function(player)
    return player.kingdom == "shu" and M.hasReceived(player)
  end)
end

function M.regrant(room)
  for _, player in ipairs(M.companionRecipients(room)) do
    H.addHegMark(player, "companion")
  end
end
return M
