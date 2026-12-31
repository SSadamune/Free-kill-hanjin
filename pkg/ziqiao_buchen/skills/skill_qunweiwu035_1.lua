local skill = fk.CreateSkill { name = "ziqiao__skill_qunweiwu035_1" }
skill.ziqiaoImplemented = true
local G = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.gongsunyuan"
skill:addEffect("active", {
  prompt = "#ziqiao_huaiyi-activate",
  card_num = 0, target_num = 0, card_filter = Util.FalseFunc,
  can_use = function(self, player)
    return not player:isKongcheng() and player:usedSkillTimes(skill.name, Player.HistoryPhase) == 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    local targets = G.targets(player, skill.name, true)
    local gained = 0
    for _, p in ipairs(targets) do
      if player.dead then return end
      if not p.dead and not p:isNude() then
        local id = room:askToChooseCard(player, {
          target = p, flag = "he", skill_name = skill.name,
          prompt = "#ziqiao_huaiyi-gain::" .. p.id .. ":" .. skill.name,
        })
        room:obtainCard(player, id, false, fk.ReasonPrey, player, skill.name)
        if room:getCardOwner(id) == player then gained = gained + 1 end
      end
    end
    if gained >= 2 and not player.dead then room:loseHp(player, 1, skill.name) end
  end,
})

return skill
