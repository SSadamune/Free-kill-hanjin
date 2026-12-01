local skill = fk.CreateSkill { name = "qiao__skill_wu042_1" }
skill.qiaoImplemented = true
local O = require "packages.qiao.pkg.qiao_mode.rules.only_as"
skill:addEffect("viewas", {
  pattern = ".|.|.|.|.|basic",
  prompt = "#qiao__aocai",
  card_filter = Util.FalseFunc, view_as = Util.DummyFunc, feasible = Util.TrueFunc,
  on_use = function(self, room, use, _, params)
    local reply = O.askRestricted(room, use.from, {
      cards = room:getNCards(2), pattern = params and params.pattern or Fk.currentResponsePattern or ".|.|.|.|.|basic",
      is_response = params and params.is_response == true, extra_data = params and params.extra_data,
      skill_name = skill.name, prompt = "#qiao__aocai-choose", cancelable = true,
    })
    return reply or skill.name
  end,
  enabled_at_play = Util.FalseFunc,
  enabled_at_response = function(self, p) return Fk:currentRoom():getCurrent() ~= p end,
})

return skill
