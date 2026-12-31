-- EM(AM(WEI002/JIN009)) 司马懿 · 嘉平
-- 君主技，拥有天下纷势录；杀死孤军后按死者势力获技或摸三张。
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_simayi"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = S.flag }
skill.ziqiaoImplemented = true

local function canRecordSolo(self, event, target, p, data)
  return data.killer == p and p:hasShownSkill(skill.name) and target.kingdom ~= "unknown"
    and (data.ziqiao_fenshi_solo == nil or data.ziqiao_fenshi_faction ~= target.kingdom)
end

-- 死者已离开在场列表，只需检查是否还有同势力角色。
local function recordSolo(self, event, target, p, data)
  local faction = H.getKingdom(target)
  data.ziqiao_fenshi_faction = target.kingdom
  data.ziqiao_fenshi_solo = not table.find(p.room:getPresentPlayers(), function(other)
    return other ~= target and H.getKingdom(other) == faction
  end)
end

-- 已确定势力时保留继位前的判定，避免继位改变在场人数。
skill:addEffect(fk.BeforeGameOverJudge, {
  global = true,
  can_refresh = canRecordSolo,
  on_refresh = recordSolo,
})
skill:addEffect(fk.Death, {
  -- GameOverJudge 翻牌后，势力新确定或改变时，在〖功獒〗等死亡时技能之前补判。
  can_refresh = canRecordSolo,
  on_refresh = recordSolo,
})
-- 死亡弃牌、击杀奖惩和君死转野均已完成。孤军和灭国共用一次大旗奖励。
skill:addEffect(fk.Deathed, {
  can_trigger = function(self, event, target, p, data)
    return data.killer == p and not p.dead and p:hasShownSkill(skill.name)
      and (data.ziqiao_fenshi_solo or data.ziqiao_fenshi_extinct)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    S.grantSpoils(p.room, p, data.ziqiao_fenshi_faction)
  end,
})
Fk:loadTranslationTable {
  ["#ziqiao-fenshi-active"] = "天下纷势录：将一张手牌置于牌堆底，借用场上势力对应的出牌阶段技能",
  ["#ziqiao-fenshi-pay"] = "天下纷势录：你可以将一张手牌置于牌堆底，发动〖%arg〗",
}
return skill
