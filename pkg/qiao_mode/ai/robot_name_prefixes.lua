return {
  rules = {
    { prefix = "带甲为彩笔", chance = 70, ranges = { tactics = { 0.60, 1 }, risk = { 0.30, 1 } } },
    { prefix = "行思坐忘", chance = 50, ranges = { risk = { 0.70, 1 } } },
    { prefix = "i乔tv", chance = 50, ranges = { tactics = { -1, -0.60 }, risk = { -1, -0.30 } } },
    { prefix = "凯申物流", chance = 50, ranges = { cooperation = { 0.55, 1 }, strategy = { -1, -0.35 } } },
    { prefix = "孙焕佳", chance = 50, ranges = { strategy = { 0.75, 1 } } },
    { prefix = "抗金王小哲", chance = 50, ranges = { humanAttitude = { 0.75, 1 } } },
    { prefix = "宇宙冷漠", chance = 50, ranges = { humanAttitude = { -1, -0.75 } } },
    { prefix = "起千层浪", chance = 50, ranges = { tactics = { 0.60, 1 }, risk = { -1, -0.50 } } },
    { prefix = "故障机器人", chance = 70, ranges = { tactics = { -1, -0.40 }, risk = { 0.40, 1 } } },
    { prefix = "勇除塔菲", chance = 50, ranges = { tactics = { 0.55, 1 }, cooperation = { 0.55, 1 } } },
    { prefix = "恐惧魔王", chance = 50, ranges = { cooperation = { -1, -0.55 }, strategy = { -1, -0.50 } } },
    { prefix = "反乔复黑派", chance = 50, ranges = { strategy = { 0.65, 1 }, risk = { -1, -0.45 } } },
    { prefix = "布谷鸟", chance = 50, ranges = { cooperation = { 0.60, 1 }, humanAttitude = { -1, -0.60 } } },
    {
      prefix = "稳如老狗", chance = 35,
      ranges = { tactics = { -0.35, 0.35 }, strategy = { -0.40, 0.40 }, risk = { -0.25, 0.25 } },
    },
    { prefix = "帅气大都督", chance = 50, ranges = { strategy = { -1, -0.35 }, risk = { 0.45, 1 } } },
    { prefix = "冷酷的电脑", chance = 70, ranges = { humanAttitude = { -1, -0.40 }, risk = { -1, -0.40 } } },
    {
      prefix = "旗鼓相当的对手", chance = 50,
      ranges = {
        humanAttitude = { 0.40, 1 }, tactics = { -0.65, 0.65 }, cooperation = { -0.65, 0.65 },
        strategy = { -0.65, 0.65 }, risk = { -0.65, 0.65 },
      },
    },
    { prefix = "女同事", chance = 50, ranges = { cooperation = { 0.20, 1 }, risk = { 0.30, 0.69 } } },
    {
      prefix = "内测劳模", chance = 50,
      ranges = { strategy = { 0.45, 0.70 }, risk = { -0.14, 0.29 }, humanAttitude = { -0.55, 0.35 } },
    },
  },
  -- Only for personalities outside every range combination above.
  unmatchedRules = {
    { prefix = "July是你的谎言", chance = 50, ranges = { risk = { -0.10, 1 }, tactics = { -1, -0.05 } } },
    { prefix = "新三编剧", chance = 50, ranges = { risk = { -0.10, 1 }, tactics = { 0.05, 1 } } },
    { prefix = "素蝶既黑", chance = 50, ranges = { risk = { -1, -0.15 }, strategy = { 0.05, 1 } } },
    { prefix = "增殖的G", chance = 50, ranges = { risk = { -1, -0.15 }, strategy = { -1, -0.05 } } },
    { prefix = "海外延迟哥", chance = 50, ranges = { risk = { -1, -0.15 }, strategy = { -0.04, 0.04 } } },
  },
}
