-- 只改战报。技能结算、计次、语音和指示线仍走原来的技能来源。
local M = {}

Fk:loadTranslationTable {
  ["#InvokeSkillZiqiaoOther"] = "%from 发动了 %to 的〖%arg〗",
}

function M.message(actor, owner, name)
  return { type = "#InvokeSkillZiqiaoOther", from = actor, to = { owner }, arg = name }
end

-- 下列附加技强制以唯一的技能提供者为目标。其它技能的目标没有这一含义。
local ownerTargets = {
  ["ziqiao__buchen_shili&"] = "ziqiao__skill_qunwu254_2",
  ["ziqiao__lingduo_other&"] = "ziqiao__skill_jin040_2",
  ["ziqiao__xiansi_other&"] = "ziqiao__skill_shu030_1",
  ["ziqiao__chuming_other&"] = "ziqiao__skill_jin037_2",
}

function M.install(room)
  if room.ziqiaoInvocationLog then return end
  room.ziqiaoInvocationLog = true
  local sendLog = room.sendLog
  function room:sendLog(log)
    if log.type == "#InvokeSkill" or log.type == "#InvokeSkillTo" then
      -- 有的触发以持有者计次，有的以发动者计次。只采用本次发动明确给出的身份，
      -- 不从目标、代选者或嵌套询问推断，也不改写结算期间其他技能的日志。
      local event = self.logic:getCurrentEvent()
      local data = event and event.event == GameEvent.SkillEffect and event.data
      if data and data.who and data.who.id == log.from and data.skill.name == log.arg then
        -- 归信要在选完目标后选阎柔，主动点化要在选择装备后选法箓。
        -- 两者在来源确定后自行发送战报，避免先播一条没有来源的发动。
        if not data.ziqiaoLogDeferred and data.skill:getSkeleton().ziqiaoDeferredLog
          and data.skill:isInstanceOf(ActiveSkill) then
          data.ziqiaoLogDeferred = true
          return
        end
        local source = ownerTargets[log.arg]
        if source and log.to and #log.to == 1 then
          local owner = self:getPlayerById(log.to[1])
          if owner and owner ~= data.who and owner:hasShownSkill(source) then
            return sendLog(self, M.message(log.from, owner.id, source))
          end
        end
        local cost = data.skill_data.cost_data
        if type(cost) == "table" and (cost.ziqiaoInvoker or cost.ziqiaoOwner) then
          local actor, owner = cost.ziqiaoInvoker or log.from, cost.ziqiaoOwner or log.from
          if actor ~= owner then
            log = M.message(actor, owner, data.skill:getSkeleton().name)
          end
        end
      end
    end
    return sendLog(self, log)
  end
end

return M
