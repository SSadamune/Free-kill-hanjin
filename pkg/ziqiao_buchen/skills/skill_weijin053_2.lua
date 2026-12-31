local Discard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local skill = fk.CreateSkill { name = "ziqiao__skill_weijin053_2" }
skill.ziqiaoImplemented = true
skill:addEffect(fk.EventPhaseStart, {
  can_trigger = function(self, event, target, p)
    return p == target and p.phase == Player.Start and p:hasSkill(skill.name)
  end,
  on_use = function(self, event, target, p)
    p:drawCards(2, skill.name)
    local n = p:getHandcardNum() - p.maxHp
    if p.dead then return end
    local discard = {
      min_num = math.max(1, n),
      discard_mode = n > 0 and "effect" or "cost",
      cancelable = n <= 0,
      skill_name = skill.name,
      prompt = n > 0 and ("#ziqiao__skill_weijin053_2-discard:::" .. n) or "#ziqiao__skill_weijin053_2-discard-opt",
    }
    local available = Discard.check(p, discard).limits.max
    if available == 0 then return end
    discard.max_num = math.max(n, available)
    local ids = Discard.askAndDiscard(p, discard)
    p.room:addPlayerMark(p, "ziqiao_jinqu-turn", #ids)
  end,
})
skill:addEffect("maxcards", {
  correct_func = function(self, p) return p:getMark("ziqiao_jinqu-turn") end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_weijin053_2-discard"] = "进趋：弃置至少 %arg 张手牌。每弃一张，本回合〖奇制〗可发动次数和你的手牌上限各+1",
  ["#ziqiao__skill_weijin053_2-discard-opt"] = "进趋：你可以弃置任意张手牌。每弃一张，本回合〖奇制〗可发动次数和你的手牌上限各+1",
}

return skill
