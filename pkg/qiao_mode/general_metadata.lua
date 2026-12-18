-- 图鉴只读数据。武将注册、客籍、卡面描述和技能播放入口仍由各分包负责。
local credits = require "packages.qiao.pkg.qiao_mode.data.general_credits"
local voices = require "packages.qiao.pkg.qiao_mode.data.general_voice_lines"
local M = {}

-- 只取当前详情所需的一张牌。翼从台词的实际归属始终是翼从。
function M.detail(id)
  local info = credits[id]
  if not info then return nil end
  local detail = { credits = info, lines = voices[id] }
  if info.retinues then
    detail.retinues = {}
    for _, name in ipairs(info.retinues) do
      table.insert(detail.retinues, { id = name, writers = credits[name].writers, lines = voices[name] })
    end
  end
  return detail
end

-- 原生检索入口。普通版使用标准画师键，客将版由图鉴按实际插画读取。
-- 原案、单技修改、台词创作不能作为整将设计或配音提交给引擎。
function M.translations()
  local t = {}
  for id, info in pairs(credits) do
    t["designer:" .. id] = info.designer
    t["cv:" .. id] = info.cv
    if info.normal then t["illustrator:" .. id] = info.normal.illustrator end
  end
  for id, lines in pairs(voices) do
    local indices, death = {}, {}
    for _, line in ipairs(lines) do
      if line.skill then
        -- 武将专属键避免共用技能的其他持有者读到这组台词。
        local key = "$" .. line.skill .. "_" .. id
        indices[key] = (indices[key] or 0) + 1
        t[key .. indices[key]] = line.text
      elseif line.kind == "阵亡" then
        table.insert(death, line)
      end
    end
    if #death == 1 then
      t["~" .. id] = death[1].text
    elseif #death > 1 then
      local choices = {}
      for _, line in ipairs(death) do
        table.insert(choices, "【" .. line.condition .. "】" .. line.text)
      end
      t["~" .. id] = table.concat(choices, "\n")
    end
  end
  return t
end

return M
