local H = require "packages.hegemony.util"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"
local MarkCards = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.heg_mark_cards"

local skill = fk.CreateSkill { name = "ziqiao__runwei_other&" }

local function markEntries(room, player)
  local entries = {}
  for _, owner in ipairs(SP.runweiSources(room, player)) do
    for _, kind in ipairs(SP.availableHegMarks(owner)) do
      table.insert(entries, { owner = owner, kind = kind })
    end
  end
  return entries
end

local function pickEntry(room, player, entries)
  if #entries == 0 then return nil end
  if #entries == 1 then return entries[1] end
  local singleOwner = true
  for i = 2, #entries do
    if entries[i].owner ~= entries[1].owner then
      singleOwner = false
      break
    end
  end
  local choices, map = {}, {}
  for _, entry in ipairs(entries) do
    local key = singleOwner and SP.hegMarkKey(entry.kind)
      or ("ziqiao_runwei_mark_owner:" .. entry.owner.id .. "::" .. entry.kind)
    table.insert(choices, key)
    map[key] = entry
  end
  local chosen = room:askToChoice(player, {
    choices = choices,
    skill_name = skill.name,
    prompt = "#ziqiao__runwei_other-pick",
  })
  return map[chosen] or entries[1]
end

skill:addEffect("viewas", {
  anim_type = "support",
  pattern = "slash,jink",
  prompt = "#ziqiao__runwei_other&",
  interaction = function(self, player)
    local all_names = { "ziqiao__slash", "ziqiao__jink" }
    local names = player:getViewAsCardNames(skill.name, all_names)
    if #names == 0 then return end
    return UI.CardNameBox { choices = names, all_choices = all_names }
  end,
  card_filter = Util.FalseFunc,
  view_as = function(self, player, cards)
    if #cards ~= 0 then return end
    local name = self.interaction and self.interaction.data
    if name ~= "ziqiao__slash" and name ~= "ziqiao__jink" then
      local names = player:getViewAsCardNames(skill.name, { "ziqiao__slash", "ziqiao__jink" })
      if #names == 1 then
        name = names[1]
      else
        return
      end
    end
    local card = Fk:cloneCard(name)
    card.skillName = skill.name
    return card
  end,
  before_use = function(self, player, use)
    local room = player.room
    local entries = markEntries(room, player)
    if #entries == 0 then return skill.name end
    local picked = pickEntry(room, player, entries)
    if not picked then return skill.name end
    H.removeHegMark(room, picked.owner, picked.kind, 1)
    if picked.kind == "dianhou" then MarkCards.record(room, use.card, picked.kind) end
  end,
  enabled_at_play = function(self, player)
    local room = Fk:currentRoom()
    if #markEntries(room, player) == 0 then return false end
    return #player:getViewAsCardNames(skill.name, { "ziqiao__slash" }) > 0
  end,
  enabled_at_response = function(self, player, response)
    local room = Fk:currentRoom()
    if #markEntries(room, player) == 0 then return false end
    return #player:getViewAsCardNames(skill.name, { "ziqiao__slash", "ziqiao__jink" }) > 0
  end,
})

Fk:loadTranslationTable {
  ["ziqiao__runwei_other&"] = "润微·杀闪",
  [":ziqiao__runwei_other&"] = "你可以将陆郁生的一枚国战标记当【杀】或【闪】使用或打出。",
  ["#ziqiao__runwei_other&"] = "润微：将陆郁生的一枚国战标记当【杀】或【闪】使用或打出",
  ["#ziqiao__runwei_other-pick"] = "润微：选择要消耗的陆郁生国战标记",
  ["ziqiao_runwei_mark_owner"] = "%src 的 %arg",
}

return skill
