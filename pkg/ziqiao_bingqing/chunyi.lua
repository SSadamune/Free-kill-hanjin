local H = require "packages.hegemony.util"
local Ci = require "packages.ziqiao_hanjin.pkg.ziqiao_generals.util.jin_ci"
local S = require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing.shi"
local Dianhou = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.dianhou"
local M = { root = "ziqiao__skill_wu027_2", attached = "ziqiao__chunyi_other&" }

local function choices(p)
  local list = {}
  for _, name in ipairs({ "yinyangfish", "companion", "vanguard" }) do
    if p:getMark("@!!" .. name) > 0 then table.insert(list, "@!!" .. name) end
  end
  if p:getMark(Dianhou.mark) > 0 then table.insert(list, Dianhou.mark) end
  table.insertTable(list, Ci.cards(p))
  return list
end

local function providerFor(p, players, ignoreNullified)
  return table.find(players, function(provider)
    return not provider:isFakeSkill(Fk.skills[M.root])
      and provider:hasShownSkill(M.root, ignoreNullified) and S.allies(provider, p)
  end) ~= nil
end

function M.sync(room)
  local providers = table.filter(room:getPresentPlayers(), function(p)
    return p:hasShownSkill(M.root, true)
  end)
  for _, p in ipairs(room.players) do
    local eligible = S.present(p) and not p:hasShownSkill(M.root, true) and providerFor(p, providers, true)
    local attached = p:hasSkill(M.attached, true, true)
    if eligible and not attached then
      room:handleAddLoseSkills(p, M.attached, nil, false, true)
    elseif attached and not eligible then
      room:handleAddLoseSkills(p, "-" .. M.attached, nil, false, true)
    end
  end
end

local function available(p)
  return S.present(p) and #choices(p) > 0 and providerFor(p, Fk:currentRoom():getPresentPlayers())
end

function M.addWine(skill)
  skill:addEffect("viewas", {
    pattern = "analeptic",
    interaction = function(self, p)
      local list = choices(p)
      if #list > 0 then return UI.ComboBox { choices = list, default = list[1] } end
    end,
    card_filter = Util.FalseFunc,
    view_as = function(self, p, cards)
      if #cards ~= 0 or not available(p) then return end
      local card = Fk:cloneCard("ziqiao__analeptic")
      card.skillName = skill.name
      return card
    end,
    before_use = function(self, p, use)
      local chosen = self.interaction.data
      if not available(p) or not table.contains(choices(p), chosen) then return skill.name end
      if chosen == Dianhou.mark then
        H.removeHegMark(p.room, p, Dianhou.kind, 1)
      elseif chosen:startsWith("@!!") then
        H.removeHegMark(p.room, p, chosen:sub(4), 1)
      elseif not Ci.consume(p.room, p, chosen) then
        return skill.name
      end
    end,
    enabled_at_play = function(self, p) return available(p) end,
    enabled_at_response = function(self, p, response) return not response and available(p) end,
  })
end
return M
