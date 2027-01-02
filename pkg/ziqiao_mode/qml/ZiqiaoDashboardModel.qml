// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk
import LunarLtk
import LunarLtk.Models as LtkModels

LtkModels.DashboardModel {
  // 原生 addSkill 的点击回调通过 roomScene.activateSkill 提交原技能 ID。
  required property var roomScene

  // 按按钮实例保存全名，切换视角或重新获得同名技能时重新读取。
  property var buttonNames: new Map()

  function applyName(model, fullName) {
    const info = Lua.ev(`ClientInstance:skillButtonInfo(${JSON.stringify(model.origName)}, ${JSON.stringify(fullName)}, ${model.isPrelight})`);
    if (info.label === false) {
      // 原生面板可能仍在遍历 skills。延后删除，只处理届时仍需隐藏的实例。
      Qt.callLater(removeHiddenButtons);
    } else if (model.name !== info.label) {
      model.name = info.label;
    }
    return { fullName, dynamic: info.dynamic, hidden: info.label === false };
  }

  function removeHiddenButtons() {
    const visible = Array.from(skills).filter(model => !buttonNames.get(model)?.hidden);
    if (visible.length !== skills.length) skills = visible;
  }

  onSkillsChanged: {
    const next = new Map();
    for (const model of skills)
      next.set(model, buttonNames.get(model) ?? applyName(model, model.name));
    buttonNames = next;
  }

  onFakeSkillsChanged: {
    for (const model of fakeSkills) {
      if (model.name.length >= 4) applyName(model, model.name);
    }
  }

  // 保留 v0.5.28 两套核心的失效、次数和手牌刷新。只为动态技能重取名称，
  // 全名变化时先算出简称，避免把全名写入按钮再触发一次网格排版。
  function refreshData() {
    const p = Lua.selfPlayer;
    for (const model of skills) {
      const skill = Ltk.getSkill(model.origName);
      model.nullified = !skill.isEffectable(p);
      model.times = skill.getTimes(p);
      const state = buttonNames.get(model);
      if (!state?.dynamic) continue;
      const name = Lua.ev(`Fk:getSkillName(${JSON.stringify(model.origName)}, nil, ${p._L})`);
      if (name !== state.fullName) buttonNames.set(model, applyName(model, name));
    }
    for (const card of handcards) card.refreshData();
  }
}
