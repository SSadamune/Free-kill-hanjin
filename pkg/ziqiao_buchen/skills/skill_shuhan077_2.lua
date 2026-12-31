local skill = fk.CreateSkill { name = "ziqiao__skill_shuhan077_2", tags = {Skill.Compulsory} }
skill.ziqiaoImplemented = true
local O = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.only_as"
local H = require "packages.hegemony.util"
local L = require "packages.ziqiao_hanjin.pkg.ziqiao_buchen.lower.util"
local excluded = "ziqiao_yingshou_in_array"
O.define("ziqiao_yingshou", {
  skill = skill.name, match = {suits = {Card.Heart}, types = {Card.TypeTrick}},
  conversions = {{name = "ziqiao__slash", modes = {"use"}}}, view_zones = {"hand", "handly", "equip"}, ignore_mark = excluded,
})
O.addViewAsEffect(skill, "ziqiao_yingshou", "#ziqiao_yingshou-slash")
local function uid(p) return skill.name .. ":" .. p.id end
local function sync(p)
  local room = p.room
  room:setPlayerMark(p, excluded, L.inArray(p) and 1 or 0)
  if not O.getSource(room, uid(p)) then O.addSource(room, {id = uid(p), def = "ziqiao_yingshou", holder = p}) else O.refresh(room) end
end
skill:addAcquireEffect(function(self, p) sync(p) end)
skill:addLoseEffect(function(self, p) O.removeSource(p.room, uid(p)) end)
for _, timing in ipairs({fk.GameStart, fk.GeneralRevealed, fk.GeneralShown, fk.GeneralHidden, fk.Deathed, fk.TurnStart, H.PlayerRemoved, H.GeneralRemoved, fk.AfterPropertyChange, fk.AfterPlayerRevived}) do
  skill:addEffect(timing, {
    can_refresh = function(self, event, target, p) return not p.dead and p:hasSkill(skill.name, true) end,
    on_refresh = function(self, event, target, p) sync(p) end,
  })
end
skill:addEffect(fk.CardUsing, {
  can_trigger = function(self, event, target, p, data)
    if not p:hasSkill(skill.name) or data.card.trueName ~= "slash" or not L.yingshouDraw(p, target) then return false end
    return #p.room.logic:getEventsOfScope(GameEvent.UseCard, 2, function(e)
      return e.data.from == target and e.data.card.trueName == "slash"
    end, Player.HistoryTurn) == 1
  end,
  on_use = function(self, event, target) target:drawCards(1, skill.name) end,
})
Fk:loadTranslationTable {["#ziqiao_yingshou-slash"] = "应绶：将一张红桃锦囊牌当【杀】使用"}

return skill
