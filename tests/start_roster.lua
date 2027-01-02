local support = __dofile("../../../tests/support/hegemony.lua")
local Personality = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.personality"
local RobotNamePrefixes = require "packages.ziqiao_hanjin.pkg.ziqiao_mode.ai.robot_name_prefixes"
local selections = {
  [101] = { "ziqiao_heg__wu001", "ziqiao_heg__jin014" },
  [102] = { "ziqiao_heg__jin006", "ziqiao_heg__jin018" },
}

local function withClient(view, fn)
  local previousClient, previousSelf, previousRoom = ClientInstance, Self, RoomInstance
  ClientInstance, Self, RoomInstance = view.client, view.player, nil
  local ok, err = pcall(fn)
  view.client, view.player = ClientInstance, Self
  ClientInstance, Self, RoomInstance = previousClient, previousSelf, previousRoom
  if not ok then error(err, 0) end
end

local function dispatch(view, command, data, isRequest)
  withClient(view, function() ClientCallback(view.cpp, command, data, isRequest) end)
end

local function newView()
  local cpp = FkTest.createFakeClient()
  local view = { cpp = cpp, client = Client:new(cpp), allianceNotices = {} }
  function cpp:notifyUI(command)
    if command == "ZiqiaoRobotNamesChanged" then
      view.robotNames = ClientInstance:robotNames()
    end
  end
  return view
end

local function withRobotNameRules(rules, fn)
  local previousRules = RobotNamePrefixes.rules
  RobotNamePrefixes.rules = rules
  local ok, err = pcall(fn)
  RobotNamePrefixes.rules = previousRules
  if not ok then error(err, 0) end
end

local function expectedRobotNames(room, prefix)
  local expected = {}
  for _, player in ipairs(room.players) do
    if player.id < 0 then
      local preferences = player.ai.personalityAxes
      for _, axis in ipairs({ "tactics", "cooperation", "strategy", "risk", "humanAttitude" }) do
        lu.assertTrue(preferences[axis] >= -1 and preferences[axis] <= 1)
      end
      expected[tostring(player.id)] = prefix .. Personality.robotName(preferences):match("(#%x%x%x%x%x)$")
    end
  end
  return expected
end

local function start(backend, views, firstGame)
  return support.createRoom {
    mode = "ziqiao_heg_mode", backend = backend, realSelection = true,
    settings = { ziqiao_debug_mode = true, generalTimeout = 3 },
    configure = function(room)
      local shuffle = room.shuffleTable
      function room:shuffleTable(list)
        if list ~= self.players then return shuffle(self, list) end
        -- Return to the room with the other human first in the previous seat order.
        -- Keep a robot first in the next game's ArrangeSeats message.
        table.sort(list, function(a, b)
          if a.id > 0 and b.id > 0 then return a.id > b.id end
          return a.id < b.id
        end)
      end
      for index, id in ipairs({ 101, 102 }) do
        local view = views[id]
        local native = backend:getPlayers():at(index - 1)
        if firstGame then
          dispatch(view, "Setup", cbor.encode { id, native:getScreenName(), native:getAvatar() })
          dispatch(view, "EnterRoom", cbor.encode { 6, 15, cbor.decode(backend:settings()) })
          for _, other in ipairs(backend.players) do
            if other ~= native then
              dispatch(view, "AddPlayer", cbor.encode { other:getId(), other:getScreenName(), other:getAvatar() })
            end
          end
        end
        function native:doNotify(command, data) dispatch(view, command, data, false) end
        function native:doRequest(command, data) dispatch(view, command, data, true) end
        function native:waitForReply()
          local request = room.current_request
          if request and request.command == "CustomDialog" and request.focus_text == "AskForGeneral" then
            return cbor.encode(selections[id])
          end
          return "__cancel"
        end
      end
    end,
  }
end

Teststart_roster = {}

function Teststart_roster:testRobotNameEncodesTheFiveAxesInOrder()
  lu.assertEquals(Personality.robotName {
    tactics = -1, cooperation = 0.75, strategy = 0, risk = -0.5, humanAttitude = 1,
  }, "人工智障#0d84f")

  lu.assertEquals(Personality.robotName({
    tactics = -0.33, cooperation = -0.60, strategy = 0, risk = 0.47, humanAttitude = 0.20,
  }, function() return 0.30 end), "女同事#538b9")

  for index, digit in ipairs({ "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" }) do
    local value = 2 * (index - 1) / 15 - 1
    lu.assertEquals(Personality.robotName {
      tactics = value, cooperation = value, strategy = value, risk = value, humanAttitude = value,
    }, "人工智障#" .. string.rep(digit, 5))
  end
end

function Teststart_roster:testRobotNamePrefixCombinesMatchingRules()
  withRobotNameRules({
    { prefix = "甲", chance = 30, ranges = { tactics = { -1, 0.5 }, cooperation = { 0.4, 1 } } },
    { prefix = "乙", chance = 30, ranges = { risk = { 0, 1 } } },
    { prefix = "甲", chance = 20, ranges = { strategy = { -1, 0 } } },
    { prefix = "丙", chance = 20, ranges = { humanAttitude = { -1, -0.5 } } },
    { prefix = "丁", chance = 60, ranges = { humanAttitude = { 0.5, 1 } } },
  }, function()
    local preferences = { tactics = 0.5, cooperation = 0.4, strategy = 0, risk = 0, humanAttitude = 0 }
    local function prefixAt(value)
      return Personality.robotName(preferences, function() return value end):match("^(.+)#%x%x%x%x%x$")
    end
    lu.assertEquals(prefixAt(0.49), "甲")
    lu.assertEquals(prefixAt(0.50), "乙")
    lu.assertEquals(prefixAt(0.80), "人工智障")

    preferences.humanAttitude = -1
    lu.assertEquals(prefixAt(0.99), "丙")

    preferences.humanAttitude = 1
    lu.assertEquals(prefixAt(0.357), "甲")
    lu.assertEquals(prefixAt(0.358), "乙")
    lu.assertEquals(prefixAt(0.572), "丁")

    preferences.cooperation = 0.39
    preferences.strategy = 0.01
    preferences.risk = -0.01
    preferences.humanAttitude = 0
    lu.assertEquals(Personality.robotName(preferences, function()
      error("No matching rule should require a random draw")
    end):match("^(.+)#%x%x%x%x%x$"), "人工智障")
  end)
end

function Teststart_roster:testConfiguredRobotNamePrefixes()
  local cases = {
    { prefix = "带甲为彩笔", chance = 0.70, axes = { tactics = 0.40, risk = 0.40 } },
    { prefix = "行思坐忘", chance = 0.70, axes = { risk = 0.85 } },
    { prefix = "i乔tv", chance = 0.50, axes = { tactics = -0.45, risk = -0.45 } },
    { prefix = "凯申物流", chance = 0.50, axes = { cooperation = 0.45, strategy = -0.35 } },
    { prefix = "孙焕佳", chance = 0.50, axes = { strategy = 0.85 } },
    { prefix = "抗金王小哲", chance = 0.50, axes = { humanAttitude = 0.85 } },
    { prefix = "智械危机", chance = 0.50, axes = { humanAttitude = -0.85 } },
    { prefix = "千层浪", chance = 0.50, axes = { tactics = 0.40, strategy = 0.15 } },
    { prefix = "故障机器人", chance = 0.70, axes = { tactics = -0.10, risk = 0.15 } },
    { prefix = "勇除塔菲", chance = 0.50, axes = { tactics = 0.45, cooperation = 0.25 } },
    { prefix = "恐惧魔王", chance = 0.50, axes = { cooperation = -0.30, strategy = -0.45 } },
    { prefix = "反乔复黑派", chance = 0.50, axes = { strategy = 0.35, risk = -0.45 } },
    { prefix = "龙帝征", chance = 0.50, axes = { cooperation = 0.45, humanAttitude = -0.90 } },
    { prefix = "稳如老狗", chance = 0.35, axes = { tactics = -0.35, risk = -0.30 } },
    { prefix = "帅气大都督", chance = 0.50, axes = { strategy = -0.35, risk = 0.35 } },
    { prefix = "冷酷的电脑", chance = 0.70, axes = { risk = -0.75, humanAttitude = -0.80 } },
    { prefix = "旗鼓相当的对手", chance = 0.70, axes = { cooperation = -0.35, strategy = -0.55 } },
    { prefix = "女同事", chance = 0.50, axes = { cooperation = -0.25, risk = 0.70 } },
    { prefix = "内测劳模", chance = 0.50, axes = { cooperation = 0.45, strategy = 0.10 } },
    { prefix = "正义史官", chance = 0.50, axes = { strategy = 0, humanAttitude = -0.30 } },
    { prefix = "July是你的谎言", chance = 0.50, axes = { risk = 0.40, humanAttitude = 0.15 } },
    { prefix = "我叫磁力棒", chance = 0.50, axes = { tactics = 0.15, humanAttitude = -0.40 } },
    { prefix = "素蝶既黑", chance = 0.50, axes = { cooperation = -0.55, humanAttitude = 0.10 } },
    { prefix = "增殖的G", chance = 0.50, axes = { tactics = -0.70, strategy = -0.35 } },
    { prefix = "海外延迟哥", chance = 0.50, axes = { cooperation = 0.35, risk = -0.30 } },
    { prefix = "飞翼达洛特", chance = 0.50, axes = { tactics = 0, humanAttitude = 0.30 } },
    { prefix = "火树传人", chance = 0.50, axes = { tactics = -0.35, cooperation = -0.45 } },
    { prefix = "是啊吃什么", chance = 0.50, axes = { strategy = -0.60, humanAttitude = 0.15 } },
    { prefix = "太刀侠", chance = 0.50, axes = { cooperation = -0.70, strategy = -0.10, risk = -0.55 } },
    { prefix = "某某杀水军", chance = 0.50, axes = { cooperation = -0.35, humanAttitude = -0.30 } },
    { prefix = "布谷鸟", chance = 0.50, axes = { tactics = 0.40, cooperation = -0.40 } },
  }
  local function prefixAt(overrides, roll)
    local preferences = { tactics = 0, cooperation = 0, strategy = 0, risk = 0, humanAttitude = 0 }
    for axis, value in pairs(overrides) do preferences[axis] = value end
    return Personality.robotName(preferences, function() return roll end):match("^(.+)#%x%x%x%x%x$")
  end
  -- Check each configured threshold independently of other matching IDs.
  local byName = {}
  for _, rule in ipairs(RobotNamePrefixes.rules) do byName[rule.prefix] = rule end
  lu.assertEquals(#RobotNamePrefixes.rules, #cases)
  lu.assertEquals(byName["女同事"].ranges.cooperation, { -0.85, -0.25 })
  lu.assertEquals(byName["是啊吃什么"].ranges, { strategy = { -0.60, 0 }, humanAttitude = { 0.15, 0.75 } })
  lu.assertEquals(byName["勇除塔菲"].ranges, { tactics = { 0.45, 1 }, cooperation = { 0.25, 0.90 } })
  lu.assertEquals(byName["恐惧魔王"].ranges, { cooperation = { -1, -0.30 }, strategy = { -1, -0.45 } })
  lu.assertEquals(byName["旗鼓相当的对手"].ranges, { cooperation = { -0.35, 0.45 }, strategy = { -0.55, 0.25 } })
  lu.assertEquals(byName["内测劳模"].ranges.cooperation, { 0.45, 1 })
  local tierOne = { ["故障机器人"] = true, ["冷酷的电脑"] = true, ["旗鼓相当的对手"] = true }
  for _, case in ipairs(cases) do
    local ranges = byName[case.prefix].ranges
    local dimensions = 0
    for _ in pairs(ranges) do dimensions = dimensions + 1 end
    if tierOne[case.prefix] then lu.assertEquals(dimensions, 2, case.prefix) end
    for axis, interval in pairs(ranges) do
      for _, endpoint in ipairs(interval) do
        local steps = endpoint * 20
        lu.assertTrue(math.abs(steps - math.floor(steps + 0.5)) < 1e-9, case.prefix .. " " .. axis)
      end
      if dimensions == 1 then
        lu.assertTrue(interval[1] >= 0.85 or interval[2] <= -0.85, case.prefix .. " " .. axis)
      elseif tierOne[case.prefix] then
        local width = interval[2] - interval[1]
        lu.assertTrue(math.abs(width - 0.80) < 1e-9 or math.abs(width - 0.85) < 1e-9
          or math.abs(width - 0.90) < 1e-9, case.prefix .. " " .. axis)
      elseif dimensions == 2 then
        lu.assertTrue(interval[2] - interval[1] <= 0.70 + 1e-9, case.prefix .. " " .. axis)
      end
    end
    withRobotNameRules({ byName[case.prefix] }, function()
      lu.assertEquals(prefixAt(case.axes, case.chance - 0.001), case.prefix)
      lu.assertEquals(prefixAt(case.axes, case.chance + 0.001), "人工智障")
    end)
  end
  local function assertOutside(name, axes)
    withRobotNameRules({ byName[name] }, function()
      lu.assertEquals(prefixAt(axes, 0), "人工智障")
    end)
  end
  assertOutside("行思坐忘", { risk = 0.849 })
  assertOutside("带甲为彩笔", { tactics = 0.951, risk = 0.40 })
  assertOutside("稳如老狗", { tactics = 0, risk = 0.351 })
  assertOutside("恐惧魔王", { cooperation = -0.299, strategy = -0.45 })
  assertOutside("反乔复黑派", { strategy = 0.45, risk = -0.449 })
  assertOutside("旗鼓相当的对手", { strategy = -0.551 })
  assertOutside("旗鼓相当的对手", { strategy = 0.251 })
  withRobotNameRules({ byName["旗鼓相当的对手"] }, function()
    for _, risk in ipairs({ -1, 1 }) do
      lu.assertEquals(prefixAt({ cooperation = 0.45, strategy = 0.25, risk = risk }, 0), "旗鼓相当的对手")
    end
  end)
  assertOutside("故障机器人", { tactics = -0.951, risk = 0.15 })
  assertOutside("故障机器人", { tactics = -0.099, risk = 0.20 })
  assertOutside("故障机器人", { tactics = -0.20, risk = 0.149 })
  assertOutside("故障机器人", { tactics = -0.20, risk = 0.951 })
  assertOutside("火树传人", { tactics = -0.349, cooperation = -1 })
  assertOutside("火树传人", { tactics = -1, cooperation = -0.449 })
  local loneSurvivor = { tactics = -0.50, cooperation = -1, strategy = -0.10, risk = 0.40, humanAttitude = -0.20 }
  lu.assertEquals(prefixAt(loneSurvivor, 70 / 120 - 0.001), "故障机器人")
  lu.assertEquals(prefixAt(loneSurvivor, 70 / 120 + 0.001), "火树传人")
  assertOutside("冷酷的电脑", { humanAttitude = -0.801, risk = -0.70 })
  assertOutside("冷酷的电脑", { humanAttitude = -0.80, risk = -0.751 })
  assertOutside("冷酷的电脑", { humanAttitude = 0.001, risk = 0.10 })
  assertOutside("冷酷的电脑", { humanAttitude = -0.10, risk = 0.101 })
  local hostile = { risk = -0.70, humanAttitude = -0.85 }
  lu.assertEquals(prefixAt(hostile, 50 / 120 - 0.001), "智械危机")
  lu.assertEquals(prefixAt(hostile, 50 / 120 + 0.001), "旗鼓相当的对手")
  hostile.humanAttitude = -0.80
  lu.assertEquals(prefixAt(hostile, 0.499), "冷酷的电脑")
  lu.assertEquals(prefixAt(hostile, 0.500), "旗鼓相当的对手")
  lu.assertEquals(prefixAt({ risk = -0.65, humanAttitude = 0 }, 0), "冷酷的电脑")
  lu.assertEquals(prefixAt({ risk = -0.65, humanAttitude = 0.001 }, 0.60), "正义史官")
  local cautious = { tactics = -0.20, cooperation = 0.20, strategy = -0.10, risk = 0.10, humanAttitude = -0.20 }
  lu.assertEquals(prefixAt(cautious, 0.40), "冷酷的电脑")
  lu.assertEquals(prefixAt(cautious, 0.60), "旗鼓相当的对手")
  cautious.risk = 0.20
  lu.assertEquals(prefixAt(cautious, 0), "故障机器人")
  lu.assertEquals(prefixAt(cautious, 0.40), "稳如老狗")

  local offensiveAlly = { tactics = 0.60, cooperation = 0.55, strategy = 0.10, risk = 0.70 }
  lu.assertEquals(prefixAt(offensiveAlly, 70 / 270 - 0.001), "带甲为彩笔")
  lu.assertEquals(prefixAt(offensiveAlly, 70 / 270 + 0.001), "勇除塔菲")
  lu.assertEquals(prefixAt(offensiveAlly, 120 / 270 + 0.001), "内测劳模")
  lu.assertEquals(prefixAt(offensiveAlly, 170 / 270 + 0.001), "正义史官")
  lu.assertEquals(prefixAt(offensiveAlly, 220 / 270 + 0.001), "我叫磁力棒")
  offensiveAlly.risk = 0.85
  lu.assertEquals(prefixAt(offensiveAlly, 70 / 340 + 0.001), "行思坐忘")

  assertOutside("孙焕佳", { strategy = 0.849 })
  assertOutside("千层浪", { tactics = 0.399, strategy = 0.15 })
  assertOutside("飞翼达洛特", { tactics = -0.001, humanAttitude = 0.30 })
  assertOutside("飞翼达洛特", { tactics = 0.55, humanAttitude = 0.851 })
  local friendly = { tactics = 0.55, cooperation = 0.10, strategy = 0.81, risk = 0.05, humanAttitude = 0.85 }
  lu.assertEquals(prefixAt(friendly, 0.499), "抗金王小哲")
  lu.assertEquals(prefixAt(friendly, 0.500), "飞翼达洛特")
  assertOutside("抗金王小哲", { humanAttitude = 0.849 })
  assertOutside("智械危机", { humanAttitude = -0.849 })
  local cautiousDisruptor = { strategy = 0.85, risk = -0.45, humanAttitude = 0.20 }
  lu.assertEquals(prefixAt(cautiousDisruptor, 0.20), "孙焕佳")
  lu.assertEquals(prefixAt(cautiousDisruptor, 0.40), "反乔复黑派")
  lu.assertEquals(prefixAt(cautiousDisruptor, 0.80), "素蝶既黑")

  assertOutside("龙帝征", { cooperation = 0.449, humanAttitude = -0.35 })
  assertOutside("龙帝征", { cooperation = 0.45, humanAttitude = -0.249 })
  assertOutside("龙帝征", { cooperation = 0.45, humanAttitude = -0.901 })
  assertOutside("凯申物流", { cooperation = 0.449, strategy = -0.35 })
  assertOutside("July是你的谎言", { risk = 0.40, humanAttitude = 0.851 })
  local hostileAlly = { cooperation = 0.60, strategy = 0.30, humanAttitude = -0.85, risk = -0.80 }
  lu.assertEquals(prefixAt(hostileAlly, 0.333), "智械危机")
  lu.assertEquals(prefixAt(hostileAlly, 0.500), "龙帝征")
  lu.assertEquals(prefixAt(hostileAlly, 0.667), "内测劳模")

  -- Check overlapping attitude ranges and the upper bound of the tactics range.
  local offensive = { tactics = 0.35, cooperation = 0.06, strategy = 0.81, risk = 0.40, humanAttitude = 0.20 }
  lu.assertEquals(prefixAt(offensive, 0.499), "July是你的谎言")
  lu.assertEquals(prefixAt(offensive, 0.500), "我叫磁力棒")
  offensive.humanAttitude = 0.201
  offensive.risk = 0.399
  lu.assertEquals(prefixAt(offensive, 0), "人工智障")
  offensive.risk = 1
  lu.assertEquals(prefixAt(offensive, 0.70), "July是你的谎言")
  offensive.tactics = 0.751
  offensive.risk = 0.40
  offensive.humanAttitude = 0.20
  lu.assertEquals(prefixAt(offensive, 70 / 120 - 0.001), "带甲为彩笔")
  lu.assertEquals(prefixAt(offensive, 70 / 120 + 0.001), "July是你的谎言")
  lu.assertEquals(prefixAt({ tactics = -0.50, cooperation = 0.20, strategy = -0.51, risk = -0.12 }, 0.90), "增殖的G")
  local cooperative = { tactics = 0.90, cooperation = 0.60, strategy = -0.20, risk = 0.25 }
  lu.assertEquals(prefixAt(cooperative, 0.499), "勇除塔菲")
  lu.assertEquals(prefixAt(cooperative, 0.500), "海外延迟哥")
  assertOutside("勇除塔菲", { tactics = 0.45, cooperation = 0.249 })
  assertOutside("勇除塔菲", { tactics = 0.45, cooperation = 0.901 })
  assertOutside("女同事", { cooperation = -0.249, risk = 0.10 })
  assertOutside("女同事", { cooperation = -0.30, risk = 0.701 })
  assertOutside("海外延迟哥", { cooperation = 0.349, risk = 0.25 })
  assertOutside("海外延迟哥", { cooperation = 1, risk = 0.251 })
  assertOutside("太刀侠", { cooperation = -0.701, risk = -0.55 })
  assertOutside("太刀侠", { cooperation = -0.049, risk = 0 })
  assertOutside("太刀侠", { cooperation = -0.70, risk = -0.551 })
  assertOutside("太刀侠", { cooperation = -0.15, risk = 0.001 })
  local solo = { tactics = 0.10, cooperation = -0.60, strategy = -0.20, risk = -0.50, humanAttitude = 0.05 }
  lu.assertEquals(prefixAt(solo, 0.499), "太刀侠")
  lu.assertEquals(prefixAt(solo, 0.500), "人工智障")
  assertOutside("某某杀水军", { cooperation = -0.349, humanAttitude = -0.30 })
  assertOutside("某某杀水军", { cooperation = -1, humanAttitude = -0.851 })
  assertOutside("某某杀水军", { cooperation = -1, humanAttitude = -0.299 })
  local hostileSolo = { cooperation = -1, strategy = -0.20, risk = -1, humanAttitude = -0.30 }
  lu.assertEquals(prefixAt(hostileSolo, 0.499), "某某杀水军")
  lu.assertEquals(prefixAt(hostileSolo, 0.500), "人工智障")
  hostileSolo.humanAttitude = -0.85
  lu.assertEquals(prefixAt(hostileSolo, 0.499), "智械危机")
  lu.assertEquals(prefixAt(hostileSolo, 0.500), "某某杀水军")
  local boundary = { tactics = 0.40, cooperation = -0.36, strategy = -0.41, risk = -0.56, humanAttitude = 0.10 }
  lu.assertEquals(prefixAt(boundary, 0.499), "我叫磁力棒")
  lu.assertEquals(prefixAt(boundary, 0.500), "素蝶既黑")
  boundary.humanAttitude = 0.099
  lu.assertEquals(prefixAt(boundary, 0.500), "人工智障")
  lu.assertEquals(prefixAt({ tactics = 0.40, strategy = -0.20, risk = -0.601, humanAttitude = 0.05 }, 0), "旗鼓相当的对手")
  assertOutside("素蝶既黑", { cooperation = -0.551, humanAttitude = 0.75 })
  assertOutside("素蝶既黑", { cooperation = 0.001, humanAttitude = 0.75 })
  assertOutside("我叫磁力棒", { tactics = 0.751, humanAttitude = 0.15 })
  assertOutside("我叫磁力棒", { tactics = 0.20, humanAttitude = -0.401 })
  assertOutside("千层浪", { tactics = 1, strategy = 0.801 })
  lu.assertEquals(prefixAt({ tactics = -0.15, strategy = -0.40, risk = -0.50, humanAttitude = 1 }, 0.90), "增殖的G")
  lu.assertEquals(prefixAt({ tactics = -0.15, strategy = -0.40, risk = -0.50, humanAttitude = -1 }, 0.90), "增殖的G")
  assertOutside("增殖的G", { tactics = -0.099, strategy = -0.35 })
  assertOutside("增殖的G", { tactics = -0.15, strategy = -0.349 })
  lu.assertEquals(prefixAt({ strategy = -0.001, risk = -0.80, humanAttitude = -0.20 }, 0.70), "人工智障")
  lu.assertEquals(prefixAt({ strategy = 0, risk = -0.80, humanAttitude = -0.20 }, 0.70), "正义史官")
  lu.assertEquals(prefixAt({ strategy = 0.60, risk = -1, humanAttitude = -0.30 }, 0.50), "正义史官")
  lu.assertEquals(prefixAt({ strategy = 0.601, risk = -1, humanAttitude = -0.30 }, 0.50), "人工智障")
  assertOutside("正义史官", { strategy = 0.50, humanAttitude = 0.301 })
  assertOutside("是啊吃什么", { strategy = 0.001, humanAttitude = 0.75 })
  assertOutside("是啊吃什么", { strategy = 0, humanAttitude = 0.751 })
  assertOutside("是啊吃什么", { strategy = -0.601, humanAttitude = 0.20 })
  assertOutside("是啊吃什么", { strategy = -0.60, humanAttitude = 0.149 })
  assertOutside("布谷鸟", { tactics = 0.399, cooperation = -1 })
  assertOutside("布谷鸟", { tactics = 1, cooperation = -0.399 })
  local loneAttacker = { tactics = 1, cooperation = -1, strategy = -0.20, risk = -1, humanAttitude = 0.05 }
  lu.assertEquals(prefixAt(loneAttacker, 0.499), "布谷鸟")
  lu.assertEquals(prefixAt(loneAttacker, 0.500), "人工智障")
  local singleMatch = { tactics = -0.10, cooperation = 0.46, strategy = -0.20, risk = -0.80, humanAttitude = 0.40 }
  lu.assertEquals(prefixAt(singleMatch, 0.499), "是啊吃什么")
  lu.assertEquals(prefixAt(singleMatch, 0.500), "人工智障")
end

function Teststart_roster:testMatchingPrefixesShareOneDrawWithDefaultName()
  local preferences = { tactics = 0.10, cooperation = 0.46, strategy = -0.31, risk = 0.15, humanAttitude = 0.05 }
  lu.assertEquals(Personality.robotName(preferences, function() return 0.36 end), "海外延迟哥#8b598")
  local draws = 0
  local name = Personality.robotName(preferences, function()
    draws = draws + 1
    return 0.85
  end)
  lu.assertEquals(draws, 1)
  lu.assertEquals(name, "人工智障#8b598")
end

function Teststart_roster:testLeavingObservationDropsLateRoomMessagesUntilNextSnapshot()
  local room = support.initZiqiaoRoom()
  local ok, err = pcall(function()
    local view = newView()
    local setup = cbor.encode { 103, "Observer", "caocao" }
    dispatch(view, "Setup", setup)
    view.client.observing = true
    local observer = FkTest.createFakePlayer(103)
    local snapshot
    function observer:doNotify(command, data)
      if command == "Observe" then snapshot = data end
      dispatch(view, command, data)
    end
    room:tellRoomToObserver(observer)
    local id = room.players[2].id
    local mark = "ziqiao_observer_exit_test"
    local function checkMark(value)
      dispatch(view, "SetPlayerMark", cbor.encode { id, mark, value })
      lu.assertEquals(view.client:getPlayerById(id):getMark(mark), value)
    end
    checkMark(1)
    local card = view.client:getPlayerById(id):getCardIds("h")[1]
    lu.assertNotNil(card)
    local events = {}
    function view.cpp:notifyUI(command) table.insert(events, command) end

    -- 退观战先恢复本人，随后才回大厅。两条消息之间也可能夹着旧房间通知。
    dispatch(view, "Setup", setup)
    lu.assertEquals(view.player.id, 103)
    lu.assertNil(view.client:getPlayerById(id))
    dispatch(view, "LoseSkill", cbor.encode { id, "ziqiao__alliance" })
    dispatch(view, "EnterLobby", cbor.encode(""))
    dispatch(view, "GameLog", cbor.encode { type = "#InvokeSkill", from = id, arg = "ziqiao__alliance" })
    dispatch(view, "SetPlayerMark", cbor.encode { id, mark, 2 })
    dispatch(view, "AddSkillUseHistory", cbor.encode { id, "ziqiao__alliance", 1 })
    dispatch(view, "MoveCards", cbor.encode { { {
      from = id, toArea = Card.DiscardPile, moveReason = fk.ReasonDiscard,
      moveInfo = { { cardId = card, fromArea = Card.PlayerHand } },
    } }, 1 })
    dispatch(view, "Chat", cbor.encode { type = 1, sender = 103, msg = "hello" })
    lu.assertEquals(events, { "EnterLobby", "Chat" })
    lu.assertFalse(view.client.recording)

    events = {}
    dispatch(view, "Observe", snapshot)
    lu.assertFalse(table.contains(events, "EnterLobby"))
    checkMark(3)

    dispatch(view, "Setup", setup)
    dispatch(view, "EnterLobby", cbor.encode(""))
    view.client.observing = false
    dispatch(view, "EnterRoom", cbor.encode { 8, 15, {
      gameMode = "ziqiao_heg_mode", disabledPack = {}, disabledGenerals = {},
    } })
    dispatch(view, "AddPlayer", cbor.encode { id, "Player", "caocao" })
    lu.assertEquals(view.player.id, 103)
    checkMark(4)
  end)
  support.clearRoom()
  if not ok then error(err, 0) end
end

function Teststart_roster:testBothClientsKeepTheirOwnViewWhenTheServerRestartsWithRobots()
  local views = {}
  for id in pairs(selections) do
    local view = newView()
    views[id] = view
    local notify = view.cpp.notifyUI
    function view.cpp:notifyUI(command, data)
      notify(self, command, data)
      if command == "StartGame" then
        table.insert(view.allianceNotices, command)
        lu.assertEquals(#ClientInstance.players, 6)
        lu.assertEquals(ClientInstance.players[1].id, id)
        for _, player in ipairs(ClientInstance.players) do
          lu.assertNil(player.next)
          lu.assertEquals(type(ClientInstance:skillStates(player.id)), "table")
        end
      elseif command == "AddSkill" and data[1] == id and data[2] == "ziqiao__alliance" then
        table.insert(view.allianceNotices, data[2])
      end
    end
  end

  local previousRoom = FkTest.room
  local prefix = "测试前缀"
  local ok, err = pcall(withRobotNameRules, {
    { prefix = prefix, chance = 100, ranges = { tactics = { -1, 1 } } },
  }, function()
    local ids = { 101, 102, -11, -12, -13, -14 }
    local room = start(FkTest.createFakeRoom(ids), views, true)
    local firstNames = expectedRobotNames(room, prefix)
    for _, view in pairs(views) do
      lu.assertEquals(view.allianceNotices, { "StartGame", "ziqiao__alliance" },
        "合纵按钮需要在等候室切换到对局页面后送达")
      view.allianceNotices = {}
      lu.assertEquals(view.robotNames, firstNames)
      view.robotNames = nil
    end
    FkTest.runInRoom(function() room:gameOver("") end)
    for _, view in pairs(views) do
      withClient(view, ResetClientLua)
      lu.assertEquals(#view.client.players, 2)
    end

    -- The waiting room has received no new AddPlayer notifications for the bots.
    room = start(FkTest.createFakeRoom(ids), views, false)
    local expectedNames = expectedRobotNames(room, prefix)
    for _, view in pairs(views) do
      lu.assertEquals(view.allianceNotices, { "StartGame", "ziqiao__alliance" }, "续局也需重新发送按钮")
      lu.assertEquals(view.robotNames, expectedNames)
    end
    local checked = false
    FkTest.runInRoom(function()
      local duyu = room:getPlayerById(102)
      duyu:revealGeneral(false)
      duyu:revealGeneral(true)
      for id, view in pairs(views) do
        withClient(view, function()
          lu.assertEquals(Self.id, id)
          lu.assertEquals(view.cpp:getSelf():getId(), id)
          lu.assertEquals(table.map(ClientInstance.players, Util.IdMapper), table.map(room.players, Util.IdMapper))
          lu.assertEquals(Self:getCardIds("h"), room:getPlayerById(id):getCardIds("h"))
          lu.assertEquals(ClientInstance:getPlayerById(102).general, selections[102][1])
          lu.assertEquals(ClientInstance:getPlayerById(101).general, "anjiang")
          lu.assertEquals(Self:isFakeSkill("ziqiao__skill_wu001_1"), id == 101)
          lu.assertEquals(Self:hasShownSkill("ziqiao__skill_jin006_1"), id == 102)
        end)
      end

      local observer = FkTest.createFakePlayer(103)
      local observerView = newView()
      dispatch(observerView, "Setup", cbor.encode { 103, observer:getScreenName(), observer:getAvatar() })
      function observer:doNotify(command, data) dispatch(observerView, command, data, false) end
      room:tellRoomToObserver(observer)
      lu.assertTrue(observerView.client.settings.isObserver)
      lu.assertEquals(observerView.robotNames, expectedNames)

      local human = room:getPlayerById(101)
      local nativeName = human._splayer:getScreenName()
      human._splayer:setState(fk.Player_Trust)
      views[101].robotNames = nil
      room:playerReconnect(human.id)
      lu.assertEquals(views[101].robotNames, expectedNames)
      lu.assertEquals(expectedRobotNames(room, prefix), expectedNames)
      lu.assertEquals(views[101].player.player:getScreenName(), nativeName)

      for _, view in ipairs({ views[101], views[102], observerView }) do
        withClient(view, function()
          local seats = ClientInstance:gameOverSeats()
          for _, player in ipairs(room.players) do
            local seat = seats[tostring(player.seat)]
            lu.assertNotNil(seat.kingdom)
            lu.assertEquals(seat.robotName, expectedNames[tostring(player.id)])
          end
        end)
      end

      checked = true
      room:gameOver("")
    end)
    lu.assertTrue(checked)
  end)
  FkTest.room = previousRoom
  if not ok then error(err, 0) end
end

return { name = "start_roster" }
