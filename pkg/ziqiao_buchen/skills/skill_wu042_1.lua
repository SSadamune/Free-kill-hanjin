local skill = fk.CreateSkill { name = "ziqiao__skill_wu042_1" }
skill.ziqiaoImplemented = true
local O = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
skill:addEffect("viewas", {
  pattern = ".|.|.|.|.|basic",
  prompt = "#ziqiao__aocai",
  card_filter = Util.FalseFunc, view_as = Util.DummyFunc, feasible = Util.TrueFunc,
  on_use = function(self, room, use, _, params)
    local reply = O.askRestricted(room, use.from, {
      cards = room:getNCards(2), pattern = params and params.pattern or Fk.currentResponsePattern or ".|.|.|.|.|basic",
      is_response = params and params.is_response == true, extra_data = params and params.extra_data,
      skill_name = skill.name, prompt = "#ziqiao__aocai-choose", cancelable = true,
    })
    return reply or skill.name
  end,
  enabled_at_play = Util.FalseFunc,
  enabled_at_response = function(self, p) return Fk:currentRoom():getCurrent() ~= p end,
})

return skill
