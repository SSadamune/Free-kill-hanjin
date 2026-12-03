-- EM(AM(WEI002/JIN009)) 司马懿 · 嘉平
-- 君主技，拥有天下纷势录；杀死孤军后按死者势力获技或摸三张。
local S = require "packages.qiao.pkg.qiao_bingqing.fa_simayi"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = S.flag }
skill.qiaoImplemented = true

-- 死者在 BeforeGameOverJudge 已离开 alive_players，先于继位窗口保存死亡时的势力。
skill:addEffect(fk.BeforeGameOverJudge, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return data.killer == p and p:hasShownSkill(skill.name) and target.kingdom ~= "unknown"
  end,
  on_refresh = function(self, event, target, p, data)
    local faction = H.getKingdom(target)
    data.qiao_fenshi_faction = target.kingdom
    data.qiao_fenshi_solo = not table.find(p.room:getPresentPlayers(), function(other)
      return other ~= target and H.getKingdom(other) == faction
    end)
  end,
})
skill:addEffect(fk.Death, {
  can_trigger = function(self, event, target, p, data)
    return data.killer == p and p:hasShownSkill(skill.name) and (data.qiao_fenshi_solo or data.qiao_fenshi_extinct)
  end,
  on_cost = Util.TrueFunc,
  on_use = function(self, event, target, p, data)
    data.qiao_fenshi_rewarded = true
    S.grantSpoils(p.room, p, data.qiao_fenshi_faction)
  end,
})
Fk:loadTranslationTable {
  ["#qiao-fenshi-active"] = "天下纷势录：将一张手牌置于牌堆底，借用场上势力对应的出牌阶段技能",
  ["#qiao-fenshi-pay"] = "天下纷势录：你可以将一张手牌置于牌堆底，发动〖%arg〗",
}
return skill