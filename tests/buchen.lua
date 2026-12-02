local suites = {}
for _, name in ipairs({ "buchen_generals", "buchen_versions", "buchen_upper", "buchen_middle", "buchen_lower" }) do
  table.insert(suites, __dofile("../../../tests/" .. name .. ".lua"))
end
return table.unpack(suites)
