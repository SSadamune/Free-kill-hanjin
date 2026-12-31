local skill = fk.CreateSkill {
  name = "ziqiao__six_swords_skill",
  tags = { Skill.Compulsory },
  attached_equip = "ziqiao__six_swords",
}

local SixSwords = require "packages.ziqiao_hanjin.pkg.ziqiao_cards.six_swords"

skill:addEffect("atkrange", {
  correct_func = function(self, from)
    return SixSwords.bonus(Fk:currentRoom(), from)
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__six_swords_skill"] = "吴六剑",
}

return skill
