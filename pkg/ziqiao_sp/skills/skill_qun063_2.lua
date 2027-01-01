-- QUN063 审配 · 率然
-- 阵法技，你队列的角色数：增加后，当前队列的角色各摸一张牌；减少后，当前队列的角色各回复1点体力。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local Locked = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.locked_factions"
local Selection = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.trigger_selection"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun063_2",
}
skill.ziqiaoImplemented = true

local function isSkillEffectable(player)
  local sk = Fk.skills[skill.name]
  return sk == nil or sk:isEffectable(player)
end

local function active(player)
  return SP.present(player) and player:hasShownSkill(skill.name) and isSkillEffectable(player)
end

local function currentFormation(player)
  if not active(player) then return 0, {} end
  local others = H.getFormationRelation(player)
  if #others == 0 then return 0, {} end
  local members = table.simpleClone(others)
  table.insert(members, player)
  return #members, members
end

local function drawForFormation(room, members)
  room:sortByAction(members)
  for _, m in ipairs(members) do
    if SP.present(m) then m:drawCards(1, skill.name) end
  end
end

skill:addEffect(fk.GameStart, {
  global = true,
  anim_type = "support",
  can_trigger = function(self, event, target, player)
    return Locked.canUseOpeningSkill(player, skill.name) and #H.getFormationRelation(player) > 0
  end,
  on_cost = function(self, event, target, player)
    return player:hasShownSkill(skill.name) or Selection.askOrderInvoke(player, {
      skill_name = skill.name, prompt = "#ziqiao_shuairan-opening",
    })
  end,
  on_use = function(self, event, target, player)
    local _, members = currentFormation(player)
    drawForFormation(player.room, members)
  end,
})

local WATCH_EVENTS = {
  fk.GeneralShown,
  fk.GeneralHidden,
  fk.AfterPropertyChange,
  fk.EventAcquireSkill,
  fk.EventLoseSkill,
  fk.Death,
  fk.AfterPlayerRevived,
  fk.AfterCardsMove,
  H.PlayerRemoved,
}

for _, evt in ipairs(WATCH_EVENTS) do
  skill:addEffect(evt, {
    global = true,
    anim_type = "support",
    -- 开局已定势力时，明置前就可能有队列。技能开始生效时只记录现有人数。
    -- 队列消失时仍保留技能生效状态，以便重新成队时正常摸牌。
    can_refresh = function(self, event, target, player)
      if player == nil then return false end
      local prev = player:getMark(SP.SHUAIRAN_SIZE)
      if not active(player) then return prev > 0 or player.tag.ziqiao_shuairan_active end
      if not player.tag.ziqiao_shuairan_active and Locked.openingKingdomsEnabled(player.room) then return true end
      return prev > 0 and currentFormation(player) == 0
    end,
    on_refresh = function(self, event, target, player)
      player.tag.ziqiao_shuairan_active = active(player) or nil
      local size = currentFormation(player)
      player.room:setPlayerMark(player, SP.SHUAIRAN_SIZE, size)
    end,
    can_trigger = function(self, event, target, player)
      if player == nil or not active(player) then return false end
      local prev = player:getMark(SP.SHUAIRAN_SIZE)
      local curr = currentFormation(player)
      return curr > 0 and curr ~= prev
    end,
    on_cost = Util.TrueFunc,
    on_use = function(self, event, target, player)
      local room = player.room
      local prev = player:getMark(SP.SHUAIRAN_SIZE)
      local curr, members = currentFormation(player)
      room:setPlayerMark(player, SP.SHUAIRAN_SIZE, curr)
      if curr <= 0 or curr == prev then return end
      if curr > prev then
        drawForFormation(room, members)
      else
        room:sortByAction(members)
        for _, m in ipairs(members) do
          if SP.present(m) and m:isWounded() then
            room:recover {
              who = m,
              num = 1,
              recoverBy = player,
              skillName = skill.name,
            }
          end
        end
      end
    end,
  })
end

Fk:loadTranslationTable {
  ["#ziqiao_shuairan-opening"] = "率然：你可以明置此武将牌，令你队列中的角色各摸一张牌",
}

return skill
