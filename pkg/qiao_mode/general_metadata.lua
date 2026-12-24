-- 图鉴只读数据。武将注册、客籍、卡面描述和技能播放入口仍由各分包负责。
local credits = require "packages.qiao.pkg.qiao_mode.data.general_credits"
local voices = require "packages.qiao.pkg.qiao_mode.data.general_voice_lines"
local M = {}

-- 只有插画的旧编号也可作个人头像。不按 qiao__ 前缀推断，避免误接管技能和卡牌。
local standaloneAvatars = {
  qiao__han059 = "董扶",
  qiao__han061 = "张陵",
  qiao__jin061 = "魏华存",
  qiao__jin101 = "张盛",
  qiao__qun073 = "张琪瑛",
  qiao__qun240 = "葛玄",
  qiao__shu056 = "周群",
  qiao__shu061 = "诸葛果",
  qiao__wei059 = "管辂",
  qiao__wei100 = "周宣",
  qiao__wu081 = "孙寒华",
  qiao__wu100 = "吴范",
  qiao__ys001 = "南华老仙",
  qiao__ys002 = "胡昭",
  qiao__ys003 = "李意其",
  qiao__ys004 = "高岱",
  qiao__ys005 = "管宁",
  qiao__ys006 = "嵇康",
}

function M.isStandaloneAvatar(id)
  return standaloneAvatars[id] ~= nil
end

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

-- 图鉴按武将 ID 筛选，两版插画均可命中，包括仅有差分图的武将。
function M.matchesFace(id, field, text)
  local info = credits[id]
  if not info then return false end
  for _, face in ipairs({ info.normal, info.guest }) do
    if face[field] and face[field]:find(text, 1, true) then return true end
  end
  return false
end

local function containsLine(lines, text)
  for _, line in ipairs(lines or {}) do
    if line.text:find(text, 1, true) then return true end
  end
  return false
end

-- 与台词页共用武将及翼从归属，不按技能 ID 反查其他持有者。
function M.matchesTranscript(id, _, text)
  local detail = M.detail(id)
  if not detail then return false end
  if containsLine(detail.lines, text) then return true end
  for _, wing in ipairs(detail.retinues or {}) do
    if containsLine(wing.lines, text) then return true end
  end
  return false
end

-- 普通版使用标准画师键，客将版由图鉴按实际插画读取。
-- 两版共用核定的技能设计师，原案与修改说明另在台词页展示。
function M.translations()
  -- 这七张客将插画尚无对应的图鉴条目，按石激桑武将列表补齐头像译名。
  local t = {
    qiao_guest__han059 = "客董扶",
    qiao_guest__jin101 = "客张盛",
    qiao_guest__qun073 = "客张琪瑛",
    qiao_guest__qun240 = "客葛玄",
    qiao_guest__shu056 = "客周群",
    qiao_guest__wei059 = "客管辂",
    qiao_guest__ys006 = "客嵇康",
  }
  for id, name in pairs(standaloneAvatars) do
    if not Fk.generals[id] then t[id] = name end
  end
  for id, info in pairs(credits) do
    t["designer:" .. id] = info.designer
    t["cv:" .. id] = info.cv
    if info.normal then t["illustrator:" .. id] = info.normal.illustrator end
    -- 聊天栏直接翻译个人头像 ID，有客将插画即可，不要求登记客籍。
    if info.guest then
      local avatar = id:gsub("^qiao_heg__", "qiao_guest__")
      t[avatar] = "客" .. Fk:translate(id, "zh_CN")
    end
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
