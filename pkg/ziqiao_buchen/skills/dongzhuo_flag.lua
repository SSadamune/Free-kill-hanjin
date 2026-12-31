local M = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.upper.dongzhuo"
local H = require "packages.hegemony.util"
local skill = fk.CreateSkill { name = M.entry }
skill.ziqiaoImplemented = true

skill:addEffect("active", {
  card_num = 0,
  target_num = 0,
  prompt = "#ziqiao_mojun-activate",
  can_use = function(self, p)
    local lord = M.owner(p)
    return lord and p.phase == Player.Play and M.canSacrifice(p) and #M.options(lord) > 0
  end,
  on_use = function(self, room, effect)
    local p = effect.from
    local lord = M.owner(p)
    if not lord or not M.canSacrifice(p) then return end
    local options = M.options(lord)
    if #options == 0 then return end
    local choice = room:askToChoice(p, { choices = options, skill_name = skill.name, cancelable = true })
    if not table.contains(options, choice) or choice == "Cancel" then return end
    H.removeGeneral(p, true)
    if M.canSacrifice(p) then return end
    room:addTableMarkIfNeed(lord, M.used, choice)
    if not p.dead then
      local attached = Fk.skills[choice]
      room:useSkill(p, attached, function() attached:onUse(room, {from = p, tos = {}, cards = {}}) end)
    end
  end,
})
skill:addEffect("filter", {
  handly_cards = function(self, p) return M.assets(p) end,
})
Fk:loadTranslationTable {
  [skill.name] = "魔军洗劫令",
  [":" .. skill.name] = "群势力角色因【杀】或【决斗】造成伤害后，持旗者可以将受伤角色的一张牌置于旗上，称为“奇珍”。群势力角色出牌阶段，其可以移除副将并发动尚未以此法发动的〖焚城〗或〖乱武〗。群势力角色回合外可以将“奇珍”如手牌般使用、打出或弃置。",
  ["#ziqiao_mojun-activate"] = "魔军洗劫令：移除副将，发动〖焚城〗或〖乱武〗",
  ["ziqiao__mojun_fencheng"] = "焚城",
  ["ziqiao__mojun_luanwu"] = "乱武",
  ["#ziqiao_mojun-burn"] = "焚城：弃置至少 %arg 张牌，否则受到2点火焰伤害",
  ["#ziqiao_mojun-chaos"] = "乱武：对距离最近的另一名角色使用【杀】，否则失去1点体力",
}
return skill
