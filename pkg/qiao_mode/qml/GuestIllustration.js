// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library
.import Fk.Base 1.0 as Fk

function picture(name, guest) {
  if (!guest || !name || name === "anjiang") return undefined;
  const match = /^qiao(?:_heg)?__([A-Za-z0-9_]+)$/.exec(name);
  if (!match) return Fk.SkinBank.getGeneralExtraPic(name, "guest/");
  // 牌面始终取完整插画，跳过个人头像目录。缺图时返回 undefined，让牌面保留普通插画。
  return Fk.SkinBank.getGeneralExtraPic("qiao_guest__" + match[1], "");
}

function enabledInRoom() {
  return Fk.Lua.ev("ClientInstance:guestIllustrationsEnabled()");
}
