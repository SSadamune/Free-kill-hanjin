local skill = fk.CreateSkill { name = "qiao__skill_shuhan077_2", tags = {Skill.Compulsory} }
skill.qiaoImplemented = true
local O = require "packages.qiao.pkg.qiao_mode.rules.only_as"
local H = require "packages.hegemony.util"
local L = require "packages.qiao.pkg.qiao_buchen.lower.util"
local excluded = "qiao_yingshou_in_array"
O.define("qiao_yingshou", {
  skill = skill.name, match = {suits = {Card.Heart}, types = {Card.TypeTrick}},
  conversions = {{name = "qiao__slash", modes = {"use"}}}, view_zones = {"hand", "handly", "equip"}, ignore_mark = excluded,
})
O.addViewAsEffect(skill, "qiao_yingshou", "#qiao_yingshou-slash")
local function uid(p) return skill.name .. ":" .. p.id end
local function sync(p)
  local room = p.room
  room:setPlayerMark(p, excluded, L.inArray(p) and 1 or 0)
  if not O.getSource(room, uid(p)) then O.addSource(room, {id = uid(p), def = "qiao_yingshou", holder = p}) else O.refresh(room) end
end
skill:addAcquireEffect(function(self, p) sync(p) end)
skill:addLoseEffect(function(self, p) O.removeSource(p.room, uid(p)) end)
for _, timing in ipairs({fk.GameStart, fk.GeneralRevealed, fk.GeneralShown, fk.GeneralHidden, fk.Deathed, fk.TurnStart, H.PlayerRemoved, H.GeneralRemoved, fk.AfterPropertyChange, fk.AfterPlayerRevived}) do
  skill:addEffect(timing, {
    can_refresh = function(self, event, target, p) return not p.dead and p:hasSkill(skill.name, true) end,
    on_refresh = function(self, event, target, p) sync(p) end,
  })
end
local function allies(p, target)
  if not H.compareKingdomWith(p, target) or not L.inArray(p) then return false end
  return p == target or H.inFormationRelation(p, target) or table.find(p.room:getOtherPlayers(p), function(to) return H.inSiegeRelation(p, target, to) end)
end
skill:addEffect(fk.CardUsing, {
  can_trigger = function(self, event, target, p, data)
    if not p:hasSkill(skill.name) or data.card.trueName ~= "slash" or not allies(p, target) then return false end
    return #p.room.logic:getEventsOfScope(GameEvent.UseCard, 2, function(e)
      return e.data.from == target and e.data.card.trueName == "slash"
    end, Player.HistoryTurn) == 1
  end,
  on_use = function(self, event, target) target:drawCards(1, skill.name) end,
})
Fk:loadTranslationTable {["#qiao_yingshou-slash"] = "应绶：将一张红桃锦囊牌当【杀】使用"}

return skill
