local M = {}

M.collateral = { "qiao_target_borrowed", "qiao_target_collateral_victim" }

local function skillRoles(skill)
  local skeleton = skill and skill:getSkeleton()
  return skeleton and skeleton.qiaoTargetRoles
end

function M.label(request, id, card)
  local extra = request.extra_data or {}
  local context = extra.extra_data or extra
  local previous = context.qiaoFixedTargetRoles
  if previous and previous[tostring(id)] then return Fk:translate(previous[tostring(id)]) end

  local selected = request.selected_targets or {}
  local index = table.indexOf(selected, id)
  if index == -1 then return end
  local roles = context.qiaoTargetRoles or skillRoles(Fk.skills[request.skill_name])
  if not roles and card then
    local user = extra.fix_user and request.room:getPlayerById(extra.fix_user) or request.player
    roles = skillRoles(card:getSkill(user)) or (card.trueName == "collateral" and M.collateral)
  end
  local key
  if type(roles) == "function" then
    key = roles(request.player, selected, index)
  elseif roles then
    key = roles[index]
  end
  if key then return Fk:translate(key) end
end

function M.extraForCollateral(card, main)
  if card.trueName ~= "collateral" then return end
  if not main then return { qiaoTargetRoles = { M.collateral[1] } } end
  return { qiaoTargetRoles = { M.collateral[2] }, qiaoFixedTargetRoles = { [tostring(main.id)] = M.collateral[1] } }
end

Fk:loadTranslationTable {
  qiao_target_duel_first = "先出杀",
  qiao_target_duel_second = "后出杀",
  qiao_target_two_choices = "执行二选一",
  qiao_target_borrowed = "刀被借",
  qiao_target_collateral_victim = "人被杀",
  qiao_target_slash_victim = "被杀",
  qiao_target_ordered_slash = "使用杀",
  qiao_target_pindian_initiator = "发起拼点",
  qiao_target_pindian_opponent = "接受拼点",
  qiao_target_swap_equipment = "交换装备",
  qiao_target_swap_equipment_slash = "换装备，可被用杀",
}

return M
