local skill = fk.CreateSkill { name = "ziqiao__skill_hanqun041_2", tags = { Skill.Compulsory } }
skill.ziqiaoImplemented = true
local Only = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local key = "ziqiao_lidong"
Only.define(
  key,
  {
    skill = skill.name,
    prohibit_label = skill.name,
    match = { names = { "slash" } },
    conversions = { { name = "ziqiao__snatch", modes = { "use" } } },
    direct_zones = "any",
    view_zones = { "hand", "handly" },
  }
)
Only.addViewAsEffect(skill, key, "#ziqiao_lidong")
local function sync(p)
  local uid = key .. ":" .. p.id
  if
    p.phase == Player.Play
    and p.room.current == p
    and p:getMark("ziqiao_lidong_gained-phase") == 0
    and p:hasSkill(skill.name, true, true)
  then
    Only.addSource(p.room, { def = key, holder = p, id = uid, skill = skill.name, duration = "turn" })
  else
    Only.removeSource(p.room, uid)
  end
end
skill:addAcquireEffect(function(self, p) sync(p) end)
skill:addLoseEffect(function(self, p) Only.removeSource(p.room, key .. ":" .. p.id) end)
skill:addEffect(fk.EventPhaseStart, {
  can_refresh = function(self, event, target, p)
    return target == p and p.phase == Player.Play and p:hasSkill(skill.name, true, true)
  end,
  on_refresh = function(self, event, target, p) sync(p) end,
})
skill:addEffect(fk.EventPhaseEnd, {
  can_refresh = function(self, event, target, p) return target == p and p.phase == Player.Play end,
  on_refresh = function(self, event, target, p) Only.removeSource(p.room, key .. ":" .. p.id) end,
})
skill:addEffect(fk.AfterCardsMove, {
  global = true,
  can_refresh = function(self, event, target, p, data)
    return p.phase == Player.Play
      and p.room.current == p
      and p:getMark("ziqiao_lidong_gained-phase") == 0
      and table.find(
        data,
        function(move) return move.to == p and move.toArea == Card.PlayerHand and #move.moveInfo > 0 end
      )
  end,
  on_refresh = function(self, event, target, p)
    p.room:setPlayerMark(p, "ziqiao_lidong_gained-phase", 1)
    Only.removeSource(p.room, key .. ":" .. p.id)
  end,
})
Fk:loadTranslationTable { ["#ziqiao_lidong"] = "利动：将一张【杀】当【顺手牵羊】使用" }

return skill
