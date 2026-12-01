// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library
.import Fk.Base 1.0 as Fk

function picture(name, guest) {
  return guest && name && name !== "anjiang" ? Fk.SkinBank.getGeneralExtraPic(name, "guest/") : undefined;
}

function roomFactions(factions) {
  const result = [];
  if (!factions || typeof factions === "string" || typeof factions.length !== "number") return result;
  for (let i = 0; i < factions.length; ++i) {
    const faction = factions[i];
    if (typeof faction === "string" && faction.length > 0 && !result.includes(faction))
      result.push(faction);
  }
  if (result.length > 2) {
    const order = ["han", "wei", "shu", "wu", "qun", "jin"];
    const rank = faction => {
      const idx = order.indexOf(faction);
      return idx < 0 ? 99 : idx;
    };
    result.sort((a, b) => rank(a) - rank(b));
  }
  return result;
}

function enabledInRoom() {
  return Fk.Lua.ev("ClientInstance:guestIllustrationsEnabled()");
}
