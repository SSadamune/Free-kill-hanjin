local A = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.rules.array_summon"
local Requests = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.requests"

local M = {}

local function revealChoice(choices, prefix)
  return table.find(choices, function(choice) return choice:startsWith(prefix) end)
end

-- 两种阵法同时可用时各占一个方向，按明置的阵法技顺序发动。
function M.play(ai, name, stage)
  if name ~= A.skill or stage ~= "support" then return end
  local choices = A.choices(ai.room, ai.player)
  if #choices == 0 then return end
  ai:selectSkill(A.skill, true)
  ai.handler:updateInteraction(A.labels[choices[1]])
  local reply = Requests.reply(ai)
  if reply ~= "" then return reply end
  ai:unSelectAll()
end

-- 响应请求的候选已由规则按本局势力、暗置和禁止明置筛过。这里只接受原生
-- 亮将选项，副将优先以保留主将；只剩 Cancel 时保持暗置。
function M.reveal(choices)
  return revealChoice(choices, "revealDeputy:::")
    or revealChoice(choices, "revealMain:::")
    or revealChoice(choices, "revealAll")
    or (table.contains(choices, "Cancel") and "Cancel" or nil)
end

function M.choice(_, skillName, choices)
  if skillName == A.skill then return M.reveal(choices) end
end

return M
