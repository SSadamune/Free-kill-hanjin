-- 君主技都带锁定技标签；具体效果中的可选操作仍由各自的 on_cost 询问。
return function(spec)
  spec.tags = spec.tags or {}
  table.insertIfNeed(spec.tags, Skill.Compulsory)
  return fk.CreateSkill(spec)
end
