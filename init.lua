-- 扩展目录必须命名为 ziqiao_hanjin（游戏内路径：packages/ziqiao_hanjin）。
Fk:loadTranslationTable {
  ["ziqiao_hanjin"] = "平行时空国战",
}
Fk:addPostLoadFunc(function()
  local standard = Fk.packages.standard
  for _, page in ipairs(standard and standard.customPages or {}) do
    if page.name == "Generals Overview" then
      page.qml = { url = "packages/ziqiao_hanjin/pkg/ziqiao_mode/qml/ZiqiaoGeneralsOverview.qml" }
      break
    end
  end

  -- GeneralsOverview uses this order for its extension list.
  -- Put ziqiao_hanjin immediately after hegemony (国战).
  local names = Fk.extension_names
  local ziqiaoIndex, hegemonyIndex
  for i, name in ipairs(names) do
    if name == "ziqiao_hanjin" then ziqiaoIndex = i end
    if name == "hegemony" then hegemonyIndex = i end
  end
  if ziqiaoIndex == nil or hegemonyIndex == nil then return end
  if ziqiaoIndex == hegemonyIndex + 1 then return end
  table.remove(names, ziqiaoIndex)
  if ziqiaoIndex < hegemonyIndex then hegemonyIndex = hegemonyIndex - 1 end
  table.insert(names, hegemonyIndex + 1, "ziqiao_hanjin")
end)

local modes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode"
local packages = {
  (require "packages.ziqiao_hanjin.pkg.ziqiao_generals"),
  (require "packages.ziqiao_hanjin.pkg.ziqiao_bingqing"),
  (require "packages.ziqiao_hanjin.pkg.ziqiao_buchen"),
  (require "packages.ziqiao_hanjin.pkg.ziqiao_zongheng"),
  (require "packages.ziqiao_hanjin.pkg.ziqiao_sp"),
  (require "packages.ziqiao_hanjin.pkg.ziqiao_miaoxian"),
  (require "packages.ziqiao_hanjin.pkg.ziqiao_cards"),
  (require "packages.ziqiao_hanjin.pkg.ziqiao_yinshi"),
  table.unpack(modes),
}

-- 客将头像沿用各分包已加载的武将译名。
local GeneralMetadata = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.general_metadata"
Fk:loadTranslationTable(GeneralMetadata.translations())
return packages
