-- QUN089 吕玲绮 · 虓姬
-- 锁定技，你的攻击范围+X（X为与你势力相同的角色数）。
local PublicSkills = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.public_skills"
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_qun089_2",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

skill:addEffect("atkrange", {
  correct_func = function(self, from)
    if from == nil or not PublicSkills.isShown(from, skill.name) or not SP.present(from) then
      return 0
    end
    local room = Fk:currentRoom()
    if not room then return 0 end
    if from.kingdom == "unknown" then return 0 end
    local count = 0
    for _, p in ipairs(room:getPresentPlayers()) do
      if p == from or H.compareKingdomWith(from, p) then
        count = count + 1
      end
    end
    return count
  end,
})

return skill
