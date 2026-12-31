-- JIN044 裴秀 · 图国
-- 锁定技，与你势力相同的其他角色计算与你距离1的角色距离为1。
local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin044_1",
  tags = { Skill.Compulsory },
}
skill.ziqiaoImplemented = true

local computing = false

skill:addEffect("distance", {
  fixed_func = function(self, from, to)
    if computing or from == nil or to == nil or from == to then return nil end
    local room = Fk:currentRoom()
    if not room or not SP.present(from) or not SP.present(to) then return nil end
    computing = true
    local matched = false
    local ok, err = pcall(function()
      for _, owner in ipairs(room:getPresentPlayers()) do
        if owner ~= from and owner ~= to and owner:hasShownSkill(skill.name)
          and H.compareKingdomWith(owner, from)
          and owner:distanceTo(to) == 1 then
          matched = true
          break
        end
      end
    end)
    computing = false
    if not ok then error(err, 0) end
    if matched then return 1 end
  end,
})

return skill
