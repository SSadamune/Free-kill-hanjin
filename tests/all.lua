-- The Python runner selects one group per process. Native callers without a
-- selector can still load the full manifest.
local directory = "../../../tests/"
local selected = fk.os.getenv("ZIQIAO_TEST_SUITES")
if selected then
  local runner = lu.LuaUnit
  local startSuite, startTest, endTest = runner.startSuite, runner.startTest, runner.endTest
  local endSuite = runner.endSuite

  local function report(event)
    local stdout = fk.io.stdout
    stdout:write("\nZIQIAO_TEST " .. json.encode(event) .. "\n")
    stdout:flush()
  end

  function runner:startSuite(count, filtered)
    startSuite(self, count, filtered)
    report { event = "suite", count = count }
  end

  function runner:startTest(name)
    startTest(self, name)
    report { event = "start", name = name }
  end

  function runner:endTest()
    local node = self.result.currentNode
    endTest(self)
    local failure
    if node:isFailure() or node:isError() then
      failure = tostring(node.msg):gsub("%s+", " "):sub(1, 1000)
    end
    report { event = "end", failure = failure }
  end

  function runner:endSuite()
    endSuite(self)
    local result = self.result
    report {
      event = "summary", ran = result.runCount, passed = result.successCount,
      failed = result.failureCount, errors = result.errorCount, skipped = result.skippedCount,
    }
  end
end

local suites = {}
local function loadSuites(names)
  for _, name in ipairs(names) do
    for _, suite in ipairs({ __dofile(directory .. name .. ".lua") }) do
      suites[#suites + 1] = suite
    end
  end
end
if selected then
  loadSuites(json.decode(selected))
else
  local manifest = assert(fk.io.open(directory .. "groups.json", "r"))
  local groups = json.decode(manifest:read("*a"))
  manifest:close()
  for _, group in ipairs(groups) do loadSuites(group.suites) end
end
assert(#suites > 0, "No test suites registered")
return table.unpack(suites)
