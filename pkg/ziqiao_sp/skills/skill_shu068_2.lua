local SharedDiscard = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.discard_payment"
local SP = require "packages.ziqiao_hanjin.pkg.ziqiao_sp.common"

local skill = fk.CreateSkill { name = "ziqiao__skill_shu068_2" }

skill:addEffect(fk.EventPhaseStart, {
  anim_type = "offensive",
  can_trigger = function(self, event, target, player, data)
    return target == player and player.phase == Player.Draw
      and data ~= nil and not data.phase_end
      and SP.present(player) and player:hasSkill(skill.name)
      and #player.room.draw_pile > 0
  end,
  on_cost = function(self, event, target, player, data)
    return player.room:askToSkillInvoke(player, {
      skill_name = skill.name,
      prompt = "#ziqiao__skill_shu068_2-invoke",
    })
  end,
  on_use = function(self, event, target, player, data)
    local room = player.room
    local top = room:getNCards(3, "top")
    -- 使用第一张时可能有人摸牌。未使用的候选须一直留在处理区。
    local reserved = true
    local function inProcessing(id)
      return room:getCardArea(id) == Card.Processing
    end
    local function returnRemaining()
      if not reserved then return end
      reserved = false
      local remaining = table.filter(top, inProcessing)
      if #remaining > 0 then
        room:moveCards {
          ids = table.reverse(remaining), toArea = Card.DrawPile, drawPilePosition = 1,
          moveReason = fk.ReasonPut, skillName = skill.name, proposer = player,
          moveVisible = false, visiblePlayers = player,
        }
      end
    end
    if #top > 0 then
      room.logic:getCurrentEvent():addExitFunc(returnRemaining)
      room:moveCardTo(top, Card.Processing, nil, fk.ReasonJustMove, skill.name, nil, false, player, nil, player)
      top = table.filter(top, inProcessing)
    end
    if #top > 0 and SP.present(player) then
      room:viewCards(player, {
        cards = top,
        skill_name = skill.name,
        prompt = "#ziqiao__skill_shu068_2-view",
      })
    end

    local targetedIds = {}
    for _, cid in ipairs(top) do
      if not SP.present(player) then break end
      if room:getCardArea(cid) == Card.Processing then
        local card = Fk:getCardById(cid)
        if card and not player:prohibitUse(card)
          and #card:getAvailableTargets(player, { bypass_times = true }) > 0 then
          local use = room:askToUseRealCard(player, {
            pattern = { cid },
            expand_pile = { cid },
            skill_name = skill.name,
            prompt = "#ziqiao__skill_shu068_2-use",
            cancelable = true,
            skip = true,
            extra_data = { bypass_times = true },
          })
          if use then
            use.extra_data = use.extra_data or {}
            use.extra_data.ziqiao_zuilun_targets = targetedIds
            room:useCard(use)
          end
        end
      end
    end

    returnRemaining()
    if not SP.present(player) then return end
    local count = 0
    for _ in pairs(targetedIds) do
      count = count + 1
    end
    local x = 3 - count
    if x > 0 then
      local avail = SharedDiscard.discardableCount(player, {
        include_equip = true,
        skill_name = skill.name,
      })
      local need = math.min(x, avail)
      if need > 0 then
        room:askToDiscard(player, {
          min_num = need,
          max_num = need,
          include_equip = true,
          discard_mode = "effect",
          skill_name = skill.name,
          cancelable = false,
          prompt = "#ziqiao__skill_shu068_2-discard:::" .. need,
        })
      end
    end
  end,
})

Fk:loadTranslationTable {
  ["#ziqiao__skill_shu068_2-invoke"] = "罪论：是否观看牌堆顶三张牌并依次决定是否使用？",
  ["#ziqiao__skill_shu068_2-view"] = "罪论：最左为牌堆顶，从左到右依次决定是否使用",
  ["#ziqiao__skill_shu068_2-use"] = "罪论：你可以按顺序使用此牌",
  ["#ziqiao__skill_shu068_2-discard"] = "罪论：你需要弃置 %arg 张牌",
}

return skill
