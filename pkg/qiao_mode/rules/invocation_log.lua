-- 只改战报。技能结算、计次、语音和指示线仍走原来的技能来源。
local M = {}

Fk:loadTranslationTable {
  ["#InvokeSkillQiaoOther"] = "%from 发动了 %to 的〖%arg〗",
}

function M.message(actor, owner, name)
  return { type = "#InvokeSkillQiaoOther", from = actor, to = { owner }, arg = name }
end

-- 下列附加技强制以唯一的技能提供者为目标。其它技能的目标没有这一含义。
local ownerTargets = {
  ["qiao__buchen_shili&"] = "qiao__skill_qunwu254_2",
  ["qiao__lingduo_other&"] = "qiao__skill_jin040_2",
  ["qiao__xiansi_other&"] = "qiao__skill_shu030_1",
  ["qiao__chuming_other&"] = "qiao__skill_jin037_2",
}

function M.install(room)
  if room.qiaoInvocationLog then return end
  room.qiaoInvocationLog = true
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
        if not data.qiaoLogDeferred and data.skill:getSkeleton().qiaoDeferredLog
          and data.skill:isInstanceOf(ActiveSkill) then
          data.qiaoLogDeferred = true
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
        if type(cost) == "table" and (cost.qiaoInvoker or cost.qiaoOwner) then
          local actor, owner = cost.qiaoInvoker or log.from, cost.qiaoOwner or log.from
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
