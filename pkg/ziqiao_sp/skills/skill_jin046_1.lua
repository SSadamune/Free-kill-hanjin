-- JIN046 唐彬 · 阙足
-- 你可以通过<富甲>或<空巢>触发应变效果。
-- 实际触发接入公共 adaptation.lua（ignoreTimesCandidate、lockIgnoreTimes 与 resolve）。
local skill = fk.CreateSkill {
  name = "ziqiao__skill_jin046_1",
}
skill.ziqiaoImplemented = true

Fk:loadTranslationTable {
  ["#ziqiao__skill_jin046_1-invoke"] = "阙足：你可以通过%arg触发〈%arg2〉",
}

return skill
