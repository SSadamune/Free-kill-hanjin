local M = {}

function M.properties(command, data)
  if command == "AskForCardChosen" then
    local groups, visibility = {}, data.visible_data or {}
    for _, group in ipairs(data.card_data) do
      local known, hidden = {}, {}
      for _, id in ipairs(group[2]) do
        table.insert(visibility[tostring(id)] == false and hidden or known, id)
      end
      -- The native single-card popup shuffles unknown cards within their row.
      table.shuffle(hidden)
      table.insertTable(known, hidden)
      table.insert(groups, { group[1], known })
    end
    return { kind = "card", groups = groups, prompt = data.prompt, visibility = visibility, minimum = 1, maximum = 1 }
  elseif command == "AskForAG" then
    return { kind = "ag", groups = { { "", data[1] } }, prompt = "Please choose cards",
      minimum = 1, maximum = 1, cancelable = data[2] }
  elseif command == "AskForPoxi" then
    local extra = data.extra_data or {}
    return { kind = "poxi", groups = data.data, visibility = extra.visible_data,
      minimum = extra.min or 0, maximum = extra.max, extra = extra,
      poxiType = data.type, cancelable = data.cancelable }
  elseif command == "AskForCardsAndChoice" then
    return { kind = "choice", groups = { { "", data.cards } }, prompt = data.prompt,
      minimum = data.min, maximum = data.max, choices = data.choices,
      cancelChoices = data.cancel_choices, disabledCards = data.disabled, filterSkill = data.filter_skel,
      extra = data.extra_data }
  elseif command == "AskForMoveCardInBoard" then
    local groups = { { "", {} }, { "", {} } }
    local board = {}
    for i, id in ipairs(data.cards) do
      local position = data.cardsPosition[i]
      board[tostring(id)] = position
      table.insert(groups[position + 1][2], id)
    end
    return { kind = "board", groups = groups, players = data.playerIds, board = board,
      prompt = "Please click to move card", minimum = 1, maximum = 1 }
  end
end

return M
