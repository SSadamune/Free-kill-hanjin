-- 称号取普通版，技能描述沿用石激桑武将表。
local generals = {
  { code = "ys001", name = "南华老仙", title = "乱世辟始" },
  { code = "ys002", name = "胡昭", title = "玄虚静素" },
  { code = "ys003", name = "李意其", title = "先觉先知" },
  { code = "ys004", name = "高岱", title = "秦庭失论" },
  { code = "ys005", name = "管宁", title = "节厉冰雪" },
  { code = "ys006", name = "嵇康", title = "玉山将崩" },
}

local translations = {
  ["ziqiao__skill_ys001_1"] = "肇始",
  [":ziqiao__skill_ys001_1"] = "选将阶段，若其他角色均未选将，你可以移去此牌，成为1号位。",
  ["ziqiao__skill_ys002_1"] = "护民",
  [":ziqiao__skill_ys002_1"] = "选将阶段，你可以移去此牌，然后移去任意张势力各不相同且描述中有“伤害”的武将牌，重新获得等量的武将牌。",
  ["ziqiao__skill_ys003_1"] = "纡料",
  [":ziqiao__skill_ys003_1"] = "选将阶段，你可以移去此牌，立即发放你的起始手牌。",
  ["ziqiao__skill_ys004_1"] = "谦示",
  [":ziqiao__skill_ys004_1"] = "选将阶段，你可以移去此牌，若你的起始手牌中的基本牌数小于2，你可以展示并重摸，你可以重复此流程。",
  ["ziqiao__skill_ys005_1"] = "扶教",
  [":ziqiao__skill_ys005_1"] = "此武将牌可以作为任意势力的1.5体力副将；当你明置所有武将牌后，变更此武将牌。",
  ["ziqiao__skill_ys006_1"] = "任我",
  [":ziqiao__skill_ys006_1_plain"] = "选将阶段，你可以移去此牌，本局你可以选择禁选势力的武将。",
  [":ziqiao__skill_ys006_1"] = "选将阶段，你可以移去此牌，本局你可以选择禁选势力的武将和非禁选势力的客将。",
}

return { generals = generals, translations = translations }
