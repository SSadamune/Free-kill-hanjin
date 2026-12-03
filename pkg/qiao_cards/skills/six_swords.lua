local skill = fk.CreateSkill {
  name = "qiao__six_swords_skill",
  tags = { Skill.Compulsory },
  attached_equip = "qiao__six_swords",
}

local SixSwords = require "packages.qiao.pkg.qiao_cards.six_swords"

skill:addEffect("atkrange", {
  correct_func = function(self, from)
    return SixSwords.bonus(Fk:currentRoom(), from)
  end,
})

Fk:loadTranslationTable {
  ["qiao__six_swords_skill"] = "吴六剑",
}

return skill
