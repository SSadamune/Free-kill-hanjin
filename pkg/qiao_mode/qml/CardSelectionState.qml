import QtQuick

QtObject {
  id: root

  property var candidates: []
  property int minimum: 0
  property int maximum: candidates.length
  property bool independent: false
  property var filter: (id, prefix) => true
  property var feasible: ids => true
  property var selected: []

  readonly property bool canConfirm: accepts(selected)

  function accepts(ids) {
    return ids.length >= minimum && ids.length <= maximum && feasible(ids);
  }

  function canToggle(id) {
    if (selected.includes(id)) return true;
    const prefix = maximum === 1 ? [] : selected;
    return prefix.length < maximum && filter(id, prefix);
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
    }
  }

  function preselect(count = minimum) {
    if (independent) {
      const ids = candidates.filter(id => filter(id, [])).slice(0, count);
      if (ids.length === count && accepts(ids)) selected = ids;
      return;
    }
    // Try the minimum first. Positional filters may require a different prefix.
    function find(prefix, size) {
      if (prefix.length === size) return accepts(prefix) ? prefix : null;
      for (const id of candidates) {
        if (prefix.includes(id) || !filter(id, prefix)) continue;
        const result = find([...prefix, id], size);
        if (result) return result;
      }
      return null;
    }
    const limit = Math.min(maximum, candidates.length);
    if (limit > 0 && !accepts([]) && !candidates.some(id => filter(id, []))) return;
    for (let size = count; size <= limit; ++size) {
      const result = find([], size);
      if (result) {
        selected = result;
        return;
      }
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
