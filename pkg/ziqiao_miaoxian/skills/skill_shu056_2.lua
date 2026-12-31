local Targets = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.card_use_targets"
local skill = fk.CreateSkill { name = "ziqiao__skill_shu056_2" }
local pile, seen, shown = "$ziqiao_qian", "ziqiao_qiuqian-round", "@@ziqiao_qiuqian-turn"

skill:addEffect("active", {
  prompt = "#ziqiao-qiuqian",
  card_num = 0, target_num = 0,
  card_filter = Util.FalseFunc, target_filter = Util.FalseFunc,
  can_use = function(self, player)
    return player.phase == Player.Play and player:hasSkill(skill.name) and #player:getPile(pile) > 0
  end,
  on_use = function(self, room, effect)
    local player = effect.from
    if not self:canUse(player) then return end
    local id = room:tableRandomPick(player:getPile(pile), 1)[1]
    if not id then return end
    local card = Fk:getCardById(id, true)
    room:setCardMark(card, shown, 1)
    player:showCards(id)
    if table.contains(player:getTableMark(seen), card.trueName) then
      room:invalidateSkill(player, skill.name, "-turn")
      return
    end
    room:addTableMark(player, seen, card.trueName)
    if card.type == Card.TypeEquip or card.sub_type == Card.SubtypeDelayedTrick or card.is_passive
      or player.dead or player:isRemoved() then return end
    -- 按原牌名（包括属性）克隆，不消耗实体签，不享受效果用杀的无次数待遇。
    local virtual = Fk:cloneCard(card.name)
    virtual.skillName = skill.name
    if not player:canUse(virtual) then return end
    Targets.askToUseVirtualCard(room, player, {
      name = card.name, skill_name = skill.name, prompt = "#ziqiao-qiuqian-use:::" .. card.name,
      ziqiao_regular_use = true, cancelable = true,
      extra_data = { bypass_times = false, extraUse = false },
    })
  end,
})

Fk:loadTranslationTable {
  [shown] = "本回合已展示",
  ["#ziqiao-qiuqian"] = "求签：随机展示一张“签”，本轮首次展示此牌名时可以视为使用之",
  ["#ziqiao-qiuqian-use"] = "求签：你可以视为使用【%arg】",
}
return skill
