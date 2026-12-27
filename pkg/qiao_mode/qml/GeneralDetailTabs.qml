// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import "SkillReferenceLinks.js" as SkillLinks

QtObject {
  property Popup popup: null
  property Loader pageLoader: null
  readonly property Item page: pageLoader?.item ?? null
  readonly property SwipeView tabs: SkillLinks.findChild(page, child => child instanceof SwipeView)

  // Both native overviews keep the detail popup and its page loader private.
  function attach(overview) {
    popup = null;
    pageLoader = null;
    for (const item of overview?.data ?? []) {
      if (!(item instanceof Popup)) continue;
      const loader = SkillLinks.findChild(item.contentItem, child =>
        child instanceof Loader && /(^|\/)GeneralDetailPage\.qml$/.test(String(child.source)));
      if (!loader) continue;
      popup = item;
      pageLoader = loader;
      break;
    }
  }

  // The first layout of a hidden SwipeView can leave its ListView scrolled
  // outside all pages. Reposition after layout without changing the selected tab.
  readonly property real visibleWidth: popup?.opened && tabs ? tabs.contentItem.width : 0
  onVisibleWidthChanged: if (visibleWidth > 0) Qt.callLater(alignCurrentPage)

  function alignCurrentPage() {
    const view = tabs?.contentItem;
    if (visibleWidth > 0 && view instanceof ListView && tabs.currentIndex >= 0)
      view.positionViewAtIndex(tabs.currentIndex, ListView.Beginning);
  }
}
