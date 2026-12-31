-- ModManager 在加载扩展前设置 UsingNewCore。与当前核心的 LtkLuaUtil.qml
-- 使用同一个 require 键，确保汉晋扩展的查询方法直接作用于界面使用的表。
if UsingNewCore then
  return (require "packages.freekill-core.ltk.client.util")
end
return (require "ltk.client.util")
