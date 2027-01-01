-- 复用所借主动技的筛选，预留置底手牌，两个消耗选齐再执行。
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.fa_simayi"
local skill = fk.CreateSkill { name = "ziqiao__fenshi_selection" }
local function original(self)
  local data = self._extra_data or {}
  if data.source == S.gifts.han or data.source == S.gifts.wu then return Fk.skills[data.source] end
end

local function count(self, player, name)
  local source = original(self)
  return source and source[name](source, player) or 0
end

skill:addEffect("active", {
  include_equip = true,
  min_card_num = function(self, p) return count(self, p, "getMinCardNum") end,
  max_card_num = function(self, p) return count(self, p, "getMaxCardNum") end,
  min_target_num = function(self, p) return count(self, p, "getMinTargetNum") end,
  max_target_num = function(self, p) return count(self, p, "getMaxTargetNum") end,
  card_filter = function(self, p, id, cards, tos)
    local source = original(self)
    return source and id ~= self._extra_data.payment and source:cardFilter(p, id, cards, tos)
  end,
  target_filter = function(self, p, to, tos, cards)
    local source = original(self)
    return source and source:targetFilter(p, to, tos, cards)
  end,
  feasible = function(self, p, tos, cards)
    local source = original(self)
    return source and source:feasible(p, tos, cards)
  end,
})
Fk:loadTranslationTable {
  [skill.name] = "天下纷势录",
  [":" .. skill.name] = "为所借技能选择牌和目标，预留的手牌随后置于牌堆底。",
  ["#ziqiao-fenshi-select"] = "天下纷势录：为〖%arg〗选择牌和目标",
}
return skill
