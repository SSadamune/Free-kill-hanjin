local O = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"

-- 可授予的独立「傲才」，与不臣篇诸葛恪共用牌堆顶两张牌的观看与选牌流程：
--   * 直接使用/打出其中合法的牌；
--   * 按当前“只能当”来源转换为杀/闪等用途。
-- 原生 askToUseRealCard 不能转化，所以这里改为“先选择具体用途，再走
-- 实体牌或虚拟牌的真实请求”。
local skill = fk.CreateSkill {
  name = "ziqiao__aocai",
}

skill:addEffect("viewas", {
  pattern = ".|.|.|.|.|basic",
  anim_type = "defensive",
  prompt = "#ziqiao__aocai",
  card_filter = Util.FalseFunc,
  view_as = Util.DummyFunc,
  feasible = Util.TrueFunc,
  on_use = function(self, room, cardUseEvent, _, params)
    local player = cardUseEvent.from
    local cards = room:getNCards(2)
    local isResponse = params ~= nil and params.is_response == true
    local pattern = (params and params.pattern) or Fk.currentResponsePattern or "."
    local use = O.askRestricted(room, player, {
      cards = cards,
      pattern = pattern,
      is_response = isResponse,
      extra_data = params and params.extra_data or nil,
      skill_name = skill.name,
      prompt = "#ziqiao__aocai-choose",
      cancelable = true,
    })
    if use ~= nil then return use end
    return skill.name
  end,
  enabled_at_play = Util.FalseFunc,
  enabled_at_response = function(self, player)
    local room = Fk:currentRoom()
    return room ~= nil and room:getCurrent() ~= player
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__aocai"] = "傲才",
  [":ziqiao__aocai"] = "当你于回合外需要使用或打出基本牌时，你可以观看牌堆顶的两张牌，"
    .. "若其中有需要的牌，你可以使用或打出之；受“只能当”限制的实体牌只能按该效果提供的用途使用或打出。",
  ["#ziqiao__aocai"] = "傲才：观看牌堆顶的两张牌，并可以使用或打出其中你需要的基本牌",
  ["#ziqiao__aocai-choose"] = "傲才：选择要使用或打出的牌及用途（观看两张牌时，左侧为牌堆顶）",
}

return skill
