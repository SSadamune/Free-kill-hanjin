-- QUN063 审配 · 率然
-- 阵法技，你队列的角色数：增加后，当前队列的角色各摸一张牌；减少后，当前队列的角色各回复1点体力。
local H = require "packages.hegemony.util"
local SP = require "packages.qiao.pkg.qiao_sp.common"

local skill = fk.CreateSkill {
  name = "qiao__skill_qun063_2",
}
skill.qiaoImplemented = true

local function isSkillEffectable(player)
  local sk = Fk.skills[skill.name]
  return sk == nil or sk:isEffectable(player)
end

local function currentFormation(player)
  if not SP.present(player) or not player:hasShownSkill(skill.name)
    or not isSkillEffectable(player) then
    return 0, {}
  end
  local others = H.getFormationRelation(player)
  if #others == 0 then return 0, {} end
  local members = table.simpleClone(others)
  table.insert(members, player)
  return #members, members
end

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
    -- 队列彻底消失（curr == 0）或审配自身失活时静默把基线归零，不触发回复。
    can_refresh = function(self, event, target, player)
      if player == nil then return false end
      local prev = player:getMark(SP.SHUAIRAN_SIZE)
      if prev <= 0 then return false end
      local curr = currentFormation(player)
      return curr == 0
    end,
    on_refresh = function(self, event, target, player)
      player.room:setPlayerMark(player, SP.SHUAIRAN_SIZE, 0)
    end,
    can_trigger = function(self, event, target, player)
      if player == nil or not SP.present(player) or not player:hasShownSkill(skill.name)
        or not isSkillEffectable(player) then
        return false
      end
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
      room:sortByAction(members)
      if curr > prev then
        for _, m in ipairs(members) do
          if SP.present(m) then
            m:drawCards(1, skill.name)
          end
        end
      else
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

return skill
