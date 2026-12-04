local suites = {}
for _, name in ipairs({ "buchen_generals", "buchen_versions", "buchen_upper", "buchen_middle", "buchen_lower" }) do
  for _, suite in ipairs({ __dofile("../../../tests/" .. name .. ".lua") }) do
    suites[#suites + 1] = suite
  end
end
return table.unpack(suites)
