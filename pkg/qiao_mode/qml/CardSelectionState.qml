import QtQuick

QtObject {
  id: root

  property var candidates: []
  property int minimum: 0
  property var minimumFor: ids => minimum
  property int maximum: candidates.length
  property var filter: (id, prefix) => true
  property var feasible: ids => true
  property var selected: []

  readonly property bool canConfirm: accepts(selected)

  function accepts(ids) {
    return ids.length >= minimumFor(ids) && ids.length <= maximum && feasible(ids);
  }

  function canToggle(id) {
    if (selected.includes(id)) return true;
    const prefix = maximum === 1 ? [] : selected;
    return prefix.length < maximum && filter(id, prefix);
  }

  function selectRequired() {
    let ids = [...selected];
    while (ids.length < minimumFor(ids) && ids.length < maximum) {
      const available = candidates.filter(id => !ids.includes(id) && filter(id, ids));
      if (available.length === 0 || available.length > minimumFor(ids) - ids.length) break;
      ids = [...ids, available[0]];
    }
    if (ids.length !== selected.length) selected = ids;
  }

  function toggle(id) {
    if (!canToggle(id)) return;
    if (selected.includes(id)) {
      const kept = [];
      for (const previous of selected) {
        if (previous !== id && filter(previous, kept)) kept.push(previous);
      }
      selected = kept;
    } else {
      selected = maximum === 1 ? [id] : [...selected, id];
      selectRequired();
    }
  }

  function invert() {
    const inverted = [];
    for (const id of candidates) {
      if (inverted.length < maximum && !selected.includes(id) && filter(id, inverted)) inverted.push(id);
    }
    selected = inverted;
  }
}
