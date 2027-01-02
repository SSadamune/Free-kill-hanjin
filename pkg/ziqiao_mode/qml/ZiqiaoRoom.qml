// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk
import Fk.Components.Common
import Fk.Widgets as W
import LunarLtk
import LunarLtk.Components as LtkComponents
import LunarLtk.Components.Photo as PhotoElements
import LunarLtk.Models as LtkModels
import LunarLtk.Models.Popups as LtkPopupModels
import LunarLtk.Pages
import LunarLtk.Pages.InfoPopups as Info
import "GuestIllustration.js" as GuestIllustration
import "SkillReferenceLinks.js" as SkillLinks
import "CardMoveVisibility.js" as CardMoveVisibility

Room {
  id: room
  // 录像等沿用原生 RoomPage 的入口仍需校正详情页。汉晋图鉴自行处理。
  GeneralDetailTabs {
    property Loader overviewLoader: null
    readonly property Item overview: overviewLoader?.item ?? null
    onOverviewChanged: attach(overview && !("detailTabs" in overview) ? overview : null)
    Component.onCompleted: {
      if (room.parent?.objectName !== "roomGameLoader") return;
      overviewLoader = SkillLinks.findOverviewLoader(room.parent.parent, Controls.Popup, Loader);
    }
  }

  // 本体仅按模式名是否包含 heg_mode 选择体力图标。所有汉晋房间共用国战样式。
  Binding {
    target: Config
    property: "heg"
    when: room.visible
    value: true
  }

  property var mountDistanceLabels: ({})
  property bool guestIllustrations: false
  property var displayCardFactions: ({})
  property var kingdomGuessOptions: []
  property var localKingdomGuesses: ({})
  property int kingdomGuessRevision: 0
  property var robotNames: ({})
  readonly property alias generalCardPresentation: roomGeneralAppearance

  function refreshGeneralCardPresentation() {
    guestIllustrations = !!GuestIllustration.enabledInRoom();
    displayCardFactions = JSON.parse(Lua.ev("json.encode(ClientInstance:displayCardFactions())") ?? "{}");
    const options = JSON.parse(Lua.ev("json.encode(ClientInstance:guessableKingdoms())") ?? "[]");
    kingdomGuessOptions = Array.isArray(options) ? options : [];
    ++kingdomGuessRevision;
  }

  function playerGuessOptions(playerId) {
    kingdomGuessRevision;
    if (!playerId || playerId === -1) return kingdomGuessOptions;
    const raw = Lua.ev(`json.encode(ClientInstance:guessableKingdoms(${Number(playerId)}))`);
    const list = JSON.parse(raw ?? "[]");
    return Array.isArray(list) ? list : kingdomGuessOptions;
  }

  function localKingdomGuess(playerId) {
    kingdomGuessRevision;
    const options = playerGuessOptions(playerId);
    if (!playerId || playerId === -1) return [];
    const stored = localKingdomGuesses[playerId];
    const list = Array.isArray(stored) ? stored : (stored ? [stored] : []);
    return list.filter(kingdom => kingdom !== "unknown" && options.includes(kingdom));
  }

  function setLocalKingdomGuess(playerId, kingdoms) {
    if (!playerId || playerId === -1) return;
    const options = playerGuessOptions(playerId);
    const list = (Array.isArray(kingdoms) ? kingdoms : (kingdoms ? [kingdoms] : []))
      .filter(kingdom => kingdom && kingdom !== "unknown" && options.includes(kingdom));
    const next = Object.assign({}, localKingdomGuesses);
    if (list.length === 0) delete next[playerId];
    else next[playerId] = Array.from(new Set(list));
    localKingdomGuesses = next;
    ++kingdomGuessRevision;
  }

  function resetLocalKingdomGuesses() {
    if (Object.keys(localKingdomGuesses).length === 0) return;
    localKingdomGuesses = ({});
    ++kingdomGuessRevision;
  }
  property int pileActionRevision: 0
  property int ciRevision: 0
  property int ownHiddenGeneralsRevision: 0
  property int playerDetailSkillsRevision: 0
  property int skillStatusRevision: 0
  property int discardCount: 0
  property var activePromptSkip: null
  // null 表示整桌需要刷新，其余情况按角色 ID 合并。
  property var pendingStatusSeats: ({})

  Timer {
    id: skillStatusTimer
    interval: 50
    repeat: false
    onTriggered: room.flushSkillStatusRefresh()
  }

  function requestSkillStatusRefresh(playerId, nativeOnly = false) {
    if (playerId === undefined) pendingStatusSeats = null;
    else if (pendingStatusSeats !== null && pendingStatusSeats[playerId] !== "managed")
      pendingStatusSeats[playerId] = nativeOnly ? "native" : "managed";
    if (!skillStatusTimer.running) skillStatusTimer.start();
  }

  function flushSkillStatusRefresh() {
    const seats = pendingStatusSeats;
    pendingStatusSeats = ({});
    if (seats === null) {
      ++skillStatusRevision;
      return;
    }
    for (let i = 0; i < photoModel.count; ++i) {
      const photo = photoModel.get(i).modelData.photoItem;
      if (!photo || !seats[photo.playerid]) continue;
      const panel = photo.children.find(child => child.objectName === "ziqiaoPortraitStatusLabels");
      if (!panel) continue;
      if (seats[photo.playerid] === "native") ++panel.nativeMarkRevision;
      else ++panel.statusRevision;
    }
  }

  function skipActivePrompt() {
    const info = room.activePromptSkip;
    if (!info || !info.id) return;
    room.activePromptSkip = null;
    const targetId = info.targetId ?? room.dataModel.dashboardId;
    ClientInstance.notifyServer("PushRequest", ["ziqiao_prompt_skip", info.id, "true", String(targetId)].join(","));
    Lua.updateRequestUI("Button", "Cancel");
  }

  readonly property var promptControls: {
    room.skillStatusRevision;
    room.playerDetailSkillsRevision;
    return JSON.parse(Lua.ev("json.encode(ClientInstance:promptControls())") ?? "{}");
  }

  function setPromptMuted(skill, muted, seat) {
    if (seat !== room.promptControls.seat) return;
    if (muted && room.activePromptSkip?.id === skill && room.activePromptSkip.targetId === seat) {
      room.skipActivePrompt();
      return;
    }
    ClientInstance.notifyServer("PushRequest", ["ziqiao_prompt_button", skill, String(muted), String(seat)].join(","));
  }

  DebugMenu { id: debugSwitches; standalone: true }
  PromptSkillButtons {
    dashboard: room.dashboard
    controls: room.promptControls
    onChangeRequested: (skill, muted, seat) => room.setPromptMuted(skill, muted, seat)
    onDebugRequested: debugSwitches.clicked()
  }

  DerivedSkillsPopup { id: derivedSkillsPopup }

  InteractionSettings {
    id: interactionSettings
    dashboardId: room.promptControls.seat ?? -1
    uiScale: Config.winScale
    onResume: (skipId, targetId) => room.resumeSkippedPrompt(skipId, targetId)
  }

  function resumeSkippedPrompt(skipId, targetId) {
    if (!skipId || Lua.ev("ClientInstance.observing or ClientInstance.replaying")) return;
    const resolvedTarget = targetId ?? room.dataModel.dashboardId;
    ClientInstance.notifyServer("PushRequest", ["ziqiao_prompt_skip", skipId, "false", String(resolvedTarget)].join(","));
  }
  property bool showSeats: false

  Binding {
    target: room.agItem
    property: "visible"
    when: room.agItem !== null && room.popupItem?.kind === "ag"
    value: false
  }

  function refreshSeatVisibility() {
    showSeats = !!Lua.ev("ClientInstance:showSelectionSeats()");
  }

  function refreshRobotNames() {
    robotNames = JSON.parse(Lua.ev("json.encode(ClientInstance:robotNames())") ?? "{}");
  }

  // 处理区／卜算排列框里的实体牌仍需显示应变与合纵标记。牌面是否可见
  // 由 CardItem 的 known 守卫决定，这里只补数据并允许显示标记。
  function ziqiaoDecorateCard(card) {
    if (!card || !card.cardId) return;
    const fallback = JSON.parse(
      Lua.ev(`json.encode(ClientInstance:cardDisplayMarks(${card.cardId}))`) ?? "[]");
    if (fallback.length) {
      const marks = [...card.marks];
      for (const { k, v } of fallback) Ltk.setMark(marks, k, v);
      card.marks = marks;
    }
    card.markVisible = true;
  }

  function decorateArrangeCards() {
    const model = popupItem?.dataModel;
    if (typeof model?.prompt === "string" && model.prompt.startsWith("#ziqiao-yunzhuan:")) {
      // 〖运转〗走原生选牌框，只显示实体牌标记，不添加按牌名判重的竖排字。
      showQianMarks(popupItem);
      return;
    }
    if (!model || !model.origCards) return;
    const dict = model.cardModels ?? {};
    for (const key in dict) ziqiaoDecorateCard(dict[key]);
  }

  function showQianMarks(item) {
    for (const child of item.children) {
      if (child instanceof LtkComponents.CardItem) child.markVisible = true;
      else showQianMarks(child);
    }
  }

  function decorateProcessingCards() {
    const processing = dataModel.processing ?? [];
    for (const model of processing) {
      if (model.known) ziqiaoDecorateCard(model);
      else model.markVisible = true; // CardItem hides marks while !known
    }
    for (const card of tablePile?.cards ?? []) {
      const model = card.dataModel;
      if (model && processing.some(entry => entry.cardId === model.cardId))
        card.markVisible = true;
    }
  }


  readonly property string supportButtonLabel: {
    const fields = (dataModel.prompt ?? "").split(":");
    return (fields[0] === "#ziqiao_adaptation_support" || fields[0] === "#ziqiao_jiezhao-support") && fields[4]
      ? Lua.tr("ziqiao_condition_zhuzhan") + "→" + Lua.tr(fields[4]) : "";
  }
  SelectionHint {
    id: selectionHint
    objectName: "ziqiaoRoomSelectionHint"
    parent: room.progress.parent
    width: Math.max(0, room.width - 24)
    anchors.bottom: room.progress.bottom
    anchors.bottomMargin: Math.max(room.progress.height, nativeSelectionPrompt.implicitHeight) + 6
    anchors.horizontalCenter: room.progress.horizontalCenter
    z: 1
    visible: room.progress.visible && !room.popupItem && text !== ""
  }
  Text {
    id: nativeSelectionPrompt
    visible: false
    text: room.dataModel.promptText
    textFormat: Text.RichText
    font.pixelSize: 16
    font.family: Config.libianName
  }
  Binding {
    target: room.okButton
    property: "text"
    when: room.supportButtonLabel !== ""
    value: room.supportButtonLabel
  }
  Binding {
    target: room.okButton
    property: "width"
    when: room.supportButtonLabel !== ""
    value: Math.max(136, room.supportButtonLabel.length * 21 + 20)
  }

  TextMetrics {
    id: choiceMetrics
    font.pixelSize: 20
    font.weight: Font.Medium
  }

  function showSingleChoice(sender, request) {
    const [choices, allChoices, limits, cancelable, skill, prompt, , single] = request;
    const separateCancel = cancelable && !allChoices.includes("Cancel");
    const labels = separateCancel ? [...allChoices, "Cancel"] : allChoices;
    const buttonWidth = labels.reduce((total, label) => {
      choiceMetrics.text = Lua.tr(Ltk.processPrompt(label)).replace(/<[^>]*>/g, "");
      return total + choiceMetrics.advanceWidth + 16;
    }, 0);
    if (labels.length && buttonWidth + 24 <= room.width) {
      dataModel.askForOptions(sender, [
        choices, allChoices, limits, separateCancel, skill, prompt || `#AskForChoice:::${skill}`, single,
      ]);
    } else {
      dataModel.askForChoices(sender, request);
    }
  }

  DiscardPileButton {
    anchors.top: parent.top
    anchors.topMargin: 32
    anchors.right: parent.right
    anchors.rightMargin: 120
    z: 10
    count: room.discardCount
    onClicked: discardPanel.open()
  }

  DiscardPilePanel {
    id: discardPanel
    parent: room
    readCards: () => JSON.parse(Lua.ev("json.encode(ClientInstance:discardCardsForDisplay())"))
    onInspect: cardId => room.showInfoPopup(Qt.createComponent("LunarLtk.Pages.InfoPopups", "CardDetail"), { cardId })
  }

  function refreshDiscard() {
    discardCount = Lua.ev("ClientInstance and ClientInstance.discard_pile and #ClientInstance.discard_pile or 0");
    discardPanel.refresh();
  }

  Column {
    id: yingyanBack
    property var pending: null
    width: Math.min(parent.width - 24, Math.max(84, declared.implicitWidth))
    visible: !!pending
    enabled: false
    x: room.tablePile.x + (room.tablePile.width - width) / 2
    y: room.tablePile.y
    z: 99
    spacing: 4
    Image {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 72
      height: 100
      fillMode: Image.PreserveAspectFit
      source: SkinBank.searchBuiltinPic("/image/card/", "card-back")
    }
    Text {
      id: declared
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
      text: !yingyanBack.pending ? "" : yingyanBack.pending.from + "号位"
        + (yingyanBack.pending.targets?.length ? "  →  " + yingyanBack.pending.targets.join("、") + "号位" : "")
      color: "#fff1ce"
      style: Text.Outline
      styleColor: "#30241e"
      font.pixelSize: 16
    }
  }

  PindianDisplay {
    id: pindianDisplay
    x: room.tablePile.x
    y: room.tablePile.y
    width: room.tablePile.width
    z: 100
    cardPicture: name => SkinBank.getCardPicture(name)
  }

  function ciCardsForDisplay(playerId) {
    room.ciRevision;
    const cards = JSON.parse(Lua.ev(`json.encode(ClientInstance:ciCardsForDisplay(${playerId}))`));
    return cards === false ? null : Array.from(cards);
  }

  function edictCardsForDisplay(holderId) {
    room.skillStatusRevision;
    const cards = JSON.parse(Lua.ev(`json.encode(ClientInstance:edictCardsForDisplay(${holderId}))`));
    return cards === false ? [] : Array.from(cards);
  }

  function edictMarkCount(photo) {
    room.skillStatusRevision;
    return photo.dead || photo.playerid === 0 || photo.playerid === -1 ? false
      : Lua.ev(`ClientInstance:edictCountForDisplay(${photo.playerid})`);
  }

  function edictPanelState(holderId) {
    room.pileActionRevision;
    return JSON.parse(Lua.ev(`json.encode(ClientInstance:edictPanelState(${holderId}))`) ?? "{}");
  }

  function viewEdict(holderId) {
    if (edictPopup.visible && edictPopup.selecting) {
      if (edictPopup.holderId === holderId) return;
      Lua.updateRequestUI("ZiqiaoEdict", edictPopup.holderId, "cancel", {});
    }
    if (edictPanelState(holderId).canOpen) {
      Lua.updateRequestUI("ZiqiaoEdict", holderId, "open", {});
    } else {
      showEdictPanel(holderId, false);
    }
  }

  function showEdictPanel(holderId, selecting) {
    edictPopup.holderId = holderId;
    edictPopup.selecting = selecting;
    edictPopup.setSourceComponent(edictPile, {
      holderId,
      ids: Qt.binding(() => room.edictCardsForDisplay(holderId)),
    });
    edictPopup.open();
  }

  W.PopupItem {
    id: edictPopup
    parent: Controls.Overlay.overlay
    property int holderId
    property bool selecting: false
    // 只读时点击外部仅关闭面板。操作时允许点击面板外的手牌和选项。
    modal: !selecting
    // Size and position the popup in window coordinates, above the countdown and hand.
    readonly property real bottomLimit: (room.dashboard.y - 24) * Config.winScale
    width: Math.min(parent.width - 16 * Config.winScale, Math.max(420 * Config.winScale, parent.width * 0.6))
    height: Math.max(0, Math.min(parent.height * 0.56, bottomLimit - 36 * Config.winScale))
    x: (parent.width - width) / 2
    y: (bottomLimit - height) / 2 + 16 * Config.winScale
    focus: true
    closePolicy: selecting ? Controls.Popup.CloseOnEscape
      : Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
    background: Rectangle {
      color: "#CC2E2C27"
      radius: 5
      border.color: "#A6967A"
      border.width: 1
    }
    onAboutToShow: room.closeInfoPopup()
    onAboutToHide: {
      if (selecting) Lua.updateRequestUI("ZiqiaoEdict", holderId, "cancel", {});
    }
  }

  EggHold {
    panel: room.infoPopup.visible && room.infoPopup.item instanceof Info.PlayerDetail
      ? room.infoPopup.item : null
    playerId: panel?.dataModel?.playerid ?? 0
    onTap: button => button.clicked()
    onSend: kind => panel.givePresent(kind)
  }

  // 共用详情窗外的点击只关闭详情。需要操作手牌的诏书另用上面的独立面板。
  Binding {
    target: room.infoPopup
    property: "modal"
    value: true
  }
  Connections {
    target: room.infoPopup
    function onAboutToShow() { edictPopup.close(); }
  }
  Binding {
    target: room.okButton.parent
    property: "visible"
    when: edictPopup.visible && edictPopup.selecting
    value: false
  }

  LtkComponents.OptionArea {
    id: edictOptions
    readonly property var actions: edictPopup.selecting ? room.edictPanelState(edictPopup.holderId) : ({})
    readonly property string placeOption: actions.maxCards === 2 ? "ziqiao__edict_place_two" : "ziqiao__edict_place_one"
    readonly property string takeOption: "ziqiao__edict_take_trick"

    parent: room.okCancel.parent
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 7
    anchors.horizontalCenter: room.progress.horizontalCenter
    spacing: 20
    visible: edictPopup.visible && !!actions.selecting

    dataModel: LtkModels.OptionsModel {
      allOptions: edictOptions.actions.showTake ? [edictOptions.placeOption, edictOptions.takeOption] : [edictOptions.placeOption]
      options: allOptions
      enabledOptions: allOptions.filter(option => option === edictOptions.placeOption
        ? edictOptions.actions.canPlace : edictOptions.actions.canTake)
      single: true
      cancelable: true

      onAccepted: {
        const action = result[0] === edictOptions.takeOption ? "take" : "place";
        result = [];
        Lua.updateRequestUI("ZiqiaoEdict", edictPopup.holderId, action, {});
      }
      onRejected: Lua.updateRequestUI("ZiqiaoEdict", edictPopup.holderId, "cancel", {})
    }
  }

  Component { id: qianPile; QianPile {} }
  Component { id: ciMark; CiMarkButton {} }
  Component { id: ciPile; CiPile { onCanceled: room.closeInfoPopup() } }
  Component { id: markTooltips; PortraitMarkTooltips {} }
  Component { id: referencePane; SkillReferencePane { generalCardPresentation: roomGeneralAppearance } }
  Component { id: edictMark; EdictMarkButton {} }
  Component { id: edictPile; EdictPile {} }
  Component { id: kingdomGuess; KingdomGuessBadge {} }
  Component {
    id: promptSkipButton
    PromptSkipButton {
      anchors.right: room.okCancel.left
      anchors.rightMargin: 20
      anchors.verticalCenter: room.okCancel.verticalCenter
      visible: room.okCancel.visible && !!room.activePromptSkip
      text: room.activePromptSkip?.label ?? ""
      checkbox: room.activePromptSkip?.checkbox ?? false
      onClicked: room.skipActivePrompt()
    }
  }
  Component {
    id: statusLabels
    PortraitStatusLabels {
      id: panel
      required property Item photo
      property int statusRevision: 0
      property int nativeMarkRevision: 0
      readonly property var managedStates: {
        room.skillStatusRevision;
        panel.statusRevision;
        photo.general;
        photo.deputyGeneral;
        photo.dataModel.hp;
        photo.dataModel.maxHp;
        if (photo.dead || photo.playerid === 0 || photo.playerid === -1) return [];
        return Array.from(JSON.parse(Lua.ev(`json.encode(ClientInstance:skillStates(${photo.playerid}))`) ?? "[]"));
      }
      readonly property Item targetTip: photo.children.find(child => child instanceof PhotoElements.TargetTip) ?? null
      readonly property var targetTips: Array.from(photo.dataModel.targetTip ?? [])
      readonly property bool hasTargetPreview: targetTips.some(tip => tip?.ziqiaoPreview)
      readonly property real previewTextHeight: targetTips.reduce((height, tip) =>
        Math.max(height, (tip?.type === "warning" ? 18 : 24) * String(tip?.content ?? "").length), 1)

      x: photo.markArea.x
      width: photo.markArea.width
      anchors.bottom: photo.areasSealed.top
      visible: photo.markArea.visible && states.length > 0
      interactive: photo.markArea.enabled
      states: {
        room.skillStatusRevision;
        panel.nativeMarkRevision;
        if (photo.dead) return [];
        const managed = new Set(managedStates.map(entry => entry.id));
        const plain = value => String(value ?? "").replace(/<[^>]*>/g, "").trim();
        const entries = managedStates.slice();
        // 退出观战时，延迟刷新可能晚于玩家离开。原生 @@ 标记不保留显示数量，
        // 在同一次 Lua 查询中查找玩家并读取数量，避免沿用旧头像的玩家代理。
        const markCount = Lua.fn(`function(id, name)
          local player = ClientInstance and ClientInstance:getPlayerById(id)
          if not player then return nil end
          local value = player:getMark(name)
          return type(value) == "number" and value or 1
        end`);
        for (const mark of photo.dataModel.marks) {
          // Hegemony also sends the viewer a legacy text mark for their own seat.
          if (!mark || mark.origName === "@seat" || managed.has(mark.origName)) continue;
          const count = mark.origName.startsWith("@@") ? markCount(photo.playerid, mark.origName) : 1;
          if (count == null) return [];
          const descriptionKey = ":" + mark.origName;
          const description = Lua.tr(descriptionKey);
          const entry = {
            id: mark.origName, title: plain(mark.name), value: plain(mark.value),
            description: mark.desc || (description === descriptionKey ? "" : description),
            qml: mark.qml,
          };
          const repeats = Number.isFinite(count) ? Math.max(1, Math.floor(count)) : 1;
          for (let i = 0; i < repeats; ++i) entries.push(entry);
        }
        return entries;
      }

      Binding {
        target: panel.photo.markArea
        property: "markModel"
        value: []
      }
      // 保留旗面原文及原生悬停、点击固定交互，只扩展当前旗标的说明。
      readonly property string jiupinMark: "@!!ziqiao__jiupin_zhongzhenggao"
      readonly property string jiupinSummary: {
        const marks = Array.from(photo.dataModel.picMarks ?? []);
        if (!marks.some(mark => mark?.origName === jiupinMark)) return "";
        room.skillStatusRevision;
        return Lua.ev("ClientInstance:jiupinSummary()") ?? "";
      }
      Binding {
        target: panel.photo.picMarkArea
        property: "markModel"
        value: !panel.jiupinSummary ? panel.photo.dataModel.picMarks
          : Array.from(panel.photo.dataModel.picMarks ?? []).map(mark =>
          mark?.origName === panel.jiupinMark
            ? Object.assign({}, mark, { desc: mark.desc + "<br/><b>当前效果</b><br/>"
                + panel.jiupinSummary.replace(/\n/g, "<br/>") })
            : mark)
      }
      Binding {
        target: panel.targetTip
        property: "z"
        when: panel.targetTip !== null && (panel.visible || panel.hasTargetPreview)
        value: panel.hasTargetPreview ? 1000 : 1
      }
      Binding {
        target: panel.targetTip
        property: "scale"
        when: panel.targetTip !== null && panel.hasTargetPreview
        value: Math.min(1, Math.max(1, photo.width - 8) / Math.max(1, panel.targetTip?.width ?? 1),
          Math.max(1, photo.height - 16) / panel.previewTextHeight)
      }

      onActivated: entry => {
        const holderId = photo.playerid;
        const cards = Qt.binding(() => photo.playerid === holderId
          ? panel.managedStates.find(state => state.id === entry.id)?.cards ?? [] : []);
        if (entry.action === "edict") {
          room.viewEdict(holderId);
        } else if (entry.id === "$ziqiao_qian" && entry.qml) {
          room.showInfoPopup(qianPile, {
            cards: Qt.binding(() => {
              room.skillStatusRevision;
              panel.statusRevision;
              if (photo.playerid !== holderId) return [];
              return Array.from(JSON.parse(Lua.ev(`json.encode(ClientInstance:qianCardsForDisplay(${holderId}))`)));
            }),
          });
        } else if (entry.action === "pojun") {
          room.showInfoPopup(Qt.createComponent("LunarLtk.Pages.InfoPopups", "ViewPile"), {
            name: "ziqiao__skill_wu020_2", ids: cards,
            additional_prop: { selectable: true, known: true },
          });
        } else if (entry.action === "derivedSkills") {
          derivedSkillsPopup.openFor(panel, holderId);
        } else if (entry.action === "ziqiao_interaction_settings") {
          interactionSettings.openFor(panel, holderId);
        } else if (entry.qml) {
          const spec = entry.qml;
          const props = Object.assign({}, spec.prop);
          if (spec.model) props.dataModel = Lua.createQmlObject(spec.model);
          room.showInfoPopup(Lua.createComponent(spec), props);
        }
      }
    }
  }
  Component { id: privateGeneralModel; Binding { property: "dataModel" } }
  Component {
    id: focusedSeat
    Text {
      id: seat
      objectName: "ziqiaoFocusedSeat"
      required property Item photo
      readonly property bool ownPhoto: photo.playerid === room.dataModel.dashboardId
      readonly property bool inFocus: photo.progressBar.visible || photo.progressTip !== ""
      readonly property Item normalSeat: photo.children.find(child => child instanceof GlowText
        && child.anchors.bottomMargin === -24) ?? null
      // The core exposes the text value as progressTip. Its visual item is
      // inside the scaled image attached directly below the progress bar.
      readonly property Item focusTip: photo.children.find(child => child instanceof Image
        && /\/control\/tip(?:\.[a-z]+)?$/i.test(child.source.toString())) ?? null
      readonly property Item focusText: focusTip?.children.find(child => child instanceof Text) ?? null
      readonly property var numerals: ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]
      readonly property string numeral: numerals[photo.seatNumber - 1] ?? ""
      text: numeral === "" ? "" : numeral + "号位"
      x: {
        if (ownPhoto) return photo.photoMask.x + (photo.photoMask.width - width) / 2;
        if (focusText) return focusTip.x + (focusText.x + focusText.width / 2) * focusTip.scale - width / 2;
        return (photo.width - width) / 2;
      }
      y: {
        if (ownPhoto) return photo.photoMask.y - height - 4;
        if (focusText) return focusTip.y + (focusText.y + focusText.height) * focusTip.scale + 2;
        return photo.progressBar.y + photo.progressBar.height + 2;
      }
      z: 5
      visible: room.showSeats && photo.playerid !== 0 && photo.playerid !== -1 && numeral !== "" && inFocus
      color: "#fff2ce"
      font.family: Config.libianName
      font.pixelSize: 15
      style: Text.Outline
      styleColor: "#352a21"

      Binding {
        target: seat.normalSeat
        property: "visible"
        when: seat.normalSeat !== null && (!room.showSeats || seat.visible)
        value: false
      }
    }
  }

  GeneralCardPresentation {
    id: roomGeneralAppearance
    inRoom: true
    enabledInContext: room.guestIllustrations
    factions: room.displayCardFactions
  }

  onPopupItemChanged: {
    if (popupItem?.dataModel instanceof LtkPopupModels.GameOverModel)
      showGameOverSeats(popupItem.dataModel);
    roomGeneralAppearance.watch(popupItem);
    Qt.callLater(room.decorateArrangeCards);
  }

  function showGameOverSeats(model) {
    // 平局的 winner 为空字符串，原生模型不会触发 onWinnerChanged。
    if (model.winner === "" && model.tableModel.rowCount === 1)
      model.loadSummary();
    const seats = JSON.parse(Lua.ev("json.encode(ClientInstance:gameOverSeats())") ?? "{}");
    model.tableModel.rows = model.tableModel.rows.map((row, seat) => Object.assign({}, row, {
      role: seat === 0 ? `<b>${Lua.tr("Kingdom")}</b>` : Lua.tr(seats[seat]?.kingdom ?? "unknown"),
      scname: seats[seat]?.robotName ?? row.scname,
    }));
  }

  function bindOwnHiddenGenerals(item) {
    if (item.dataModel.playerid !== room.dataModel.dashboardId) return;
    const cardColumn = SkillLinks.findChild(item, child =>
      child.children.filter(card => card instanceof LtkComponents.GeneralCardItem).length === 2);
    if (!cardColumn) return;
    const context = privateGeneralContext.createObject(item, { player: item.dataModel });
    const cards = cardColumn.children.filter(card => card instanceof LtkComponents.GeneralCardItem);
    cards.forEach((card, index) => privateGeneralModel.createObject(item, {
      target: card,
      when: Qt.binding(() => !!context.generals[index]),
      value: Qt.binding(() => context.generals[index] ? Ltk.createGeneralCardModel(context.generals[index]) : null),
    }));
  }

  Component {
    id: privateGeneralContext

    QtObject {
      required property var player
      readonly property var generals: {
        room.ownHiddenGeneralsRevision;
        const id = player.playerid;
        if (Config.observing || Config.replaying || id !== Cpp.self.id
            || (player.general !== "anjiang" && player.deputyGeneral !== "anjiang")) return [];
        return JSON.parse(Lua.ev(`json.encode(ClientInstance:ownHiddenGenerals(${id}))`)) || [];
      }
    }
  }

  Connections {
    target: room.infoPopup

    function onItemChanged() {
      const item = room.infoPopup.item;
      roomGeneralAppearance.watch(item);
      if (item instanceof Info.PlayerDetail) {
        room.bindOwnHiddenGenerals(item);
        const tabs = SkillLinks.findChild(item, child => child instanceof Controls.SwipeView);
        const viewport = tabs?.itemAt(0);
        const text = SkillLinks.findChild(viewport, child => child instanceof LtkComponents.DescriptionText);
        SkillLinks.replaceText(referencePane, viewport, text, {
          active: Qt.binding(() => room.visible && room.infoPopup.visible && tabs.currentIndex === 0),
          rootText: (catalog, theme) => {
            room.playerDetailSkillsRevision;
            room.ownHiddenGeneralsRevision;
            item.dataModel.general;
            item.dataModel.deputyGeneral;
            const id = item.dataModel.playerid;
            if (id === 0 || id === -1 || id === undefined) return "";
            const detail = JSON.parse(Lua.ev(`json.encode(ClientInstance:playerDetailData(${id}))`));
            return SkillLinks.playerText(catalog, theme, Array.from(detail.skills), name => Lua.tr(name),
              name => Lua.evaluate(`Fk:getDescription(${JSON.stringify(name)})`), Array.from(detail.commanders));
          },
        });
      } else if (item instanceof Info.GeneralDetail) {
        const text = SkillLinks.findChild(item, child => child instanceof LtkComponents.DescriptionText);
        if (!text) return;
        SkillLinks.replaceText(referencePane, item, text, {
          width: Qt.binding(() => Math.max(0, item.width - 40)),
          x: 20,
          active: Qt.binding(() => room.visible && room.infoPopup.visible),
          rootText: (catalog, theme) => {
            const groups = Array.from(item.generals, name => ({
              name, detail: Ltk.getGeneralDetail(name), factions: roomGeneralAppearance.appearanceFor(name).factions,
            }));
            return SkillLinks.generalText(catalog, theme, groups, name => Lua.tr(name), true);
          },
        });
      }
    }
  }

  function refreshPileActions() {
    ++pileActionRevision;
    if (edictPopup.visible && edictPopup.selecting && !edictPanelState(edictPopup.holderId).selecting)
      edictPopup.close();
  }

  function refreshPrelightButtons(_, buttons) {
    const model = dataModel.dashboard;
    for (const [name, regular, prelight, prelighted] of Array.from(buttons)) {
      if (regular) model.addSkill(name, false);
      else model.loseSkill(name, false);
      if (prelight) {
        model.addSkill(name, true);
        model.prelightSkill(name, prelighted);
      } else {
        model.loseSkill(name, true);
      }
    }
  }

  function refreshSkillButtonLabels() {
    const dashboard = dataModel.dashboard;
    for (const skill of dashboard.skills) updateSkillButtonLabel(skill);
    for (const skill of dashboard.fakeSkills) updateSkillButtonLabel(skill);
  }

  function skillButtonLabel(skill) {
    if (skill.name.length < 4) return skill.name;
    return Lua.ev(`ClientInstance:skillButtonLabel(${JSON.stringify(skill.origName)}, ${JSON.stringify(skill.name)}, ${skill.isPrelight})`);
  }

  function updateSkillButtonLabel(skill) {
    const label = skillButtonLabel(skill);
    if (typeof label === "string" && label !== skill.name) skill.name = label;
    // 不在原生面板遍历 skills 时删项。稍后按当时的列表和名称重新判断。
    if (label === false && !skill.isPrelight) Qt.callLater(room.removeHiddenSkillButtons);
  }

  function removeHiddenSkillButtons() {
    const dashboard = dataModel.dashboard;
    const visibleSkills = Array.from(dashboard.skills).filter(skill => skillButtonLabel(skill) !== false);
    if (visibleSkills.length !== dashboard.skills.length)
      dashboard.skills = visibleSkills;
  }

  Connections {
    target: room.dataModel.dashboard
    function onSkillsChanged() { room.refreshSkillButtonLabels(); }
    function onFakeSkillsChanged() { room.refreshSkillButtonLabels(); }
  }

  // 外置核心定时改写已有模型。同步恢复当前按钮的简称，避免网格按全名排版一帧。
  Instantiator {
    model: room.dataModel.dashboard.skills
    delegate: Connections {
      required property var modelData
      target: modelData
      function onNameChanged() {
        if (modelData.name.length >= 4) room.updateSkillButtonLabel(modelData);
      }
    }
  }

  Column {
    id: openingCountdown
    objectName: "ziqiaoInitialPrelightCountdown"
    anchors.top: parent.top
    anchors.topMargin: 12
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.min(240, parent.width * 0.4)
    z: 10
    spacing: 2
    visible: openingAnimation.running

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: Lua.tr("ziqiao_initial_prelight")
      color: "white"
      style: Text.Outline
      styleColor: "#262626"
    }

    Controls.ProgressBar {
      id: openingProgress
      width: parent.width
      from: 0
      to: 1
      NumberAnimation on value {
        id: openingAnimation
        running: false
        from: 1
        to: 0
      }
    }
  }

  function refreshMountDistances() {
    const labels = Lua.ev("json.encode(ClientInstance:mountDistanceLabels())");
    mountDistanceLabels = JSON.parse(labels ?? "{}");
  }

  // 横置、势力、移出游戏与技能有效性都可以在坐骑未移动时变化。
  Timer {
    interval: 200
    repeat: true
    running: room.visible && room.photoModel.count > 0
    onTriggered: room.refreshMountDistances()
  }

  Component {
    id: mountRow
    DualMountRow {}
  }
  Component {
    id: equipSlotLabel
    EquipSlotLabel {}
  }

  Component {
    id: robotPersonalityName
    RobotPersonalityName {}
  }

  // 原生 SetCardMark 更新手牌和处理区。装备槽有自己的 CardModel。
  function setCardMark(sender, data) {
    const [id, mark, value] = data;
    if (mark === "@@ziqiao_qiuqian-turn" && room.infoPopup.item instanceof QianPile)
      room.requestSkillStatusRefresh();
    // 卜算等私密结算会把牌临时放进处理区。处理区中的牌在本次移动里只
    // 对卜算者可见，不能因为一次标记更新就让 refreshData() 按“区域”
    // 重算 known，否则会把暗牌牌面刷成公开。标记照常更新，牌面数据也
    // 照常刷新，只在同一次调用内恢复 known。
    const inProcessing = dataModel.processing.find(cd => cd.uniqueId === id);
    if (inProcessing) {
      Ltk.setMark(inProcessing.marks, mark, value);
      const known = inProcessing.known;
      inProcessing.refreshData();
      inProcessing.known = known;
    } else {
      dataModel.setCardMark(sender, data);
    }
    if (mark !== "@ziqiao_bajia_yu") return;
    for (let i = 0; i < photoModel.count; ++i) {
      const slots = photoModel.get(i).modelData.photoItem?.areasSealed?.items ?? [];
      for (const slot of slots) {
        const card = slot.equips.find(equip => equip.cardId === id);
        if (card) {
          Ltk.setMark(card.marks, mark, value);
          return;
        }
      }
    }
  }

  Component { id: deputyFrame; DeputyNameFrame {} }

  function bindPhotoExtras() {
    for (let i = 0; i < photoModel.count; ++i) {
      const photo = photoModel.get(i).modelData.photoItem;
      if (!photo) continue;
      roomGeneralAppearance.watch(photo);
      // 原生副将名排在分隔图之后。将框挂在分隔图内，保留文字层及原生透明度。
      const split = photo.children.find(child => child instanceof Image
        && /\/deputy-split(?:\.png)?$/.test(String(child.source)));
      // 部分客户端已在 PhotoBase 里自带势力铭牌，保留它的资源及图层。
      const hasPlate = photo.children.some(child => child instanceof Image
        && ("plateSrc" in child || /\/deputy\/[^/]+\.png(?:[?#].*)?$/.test(String(child.source))));
      if (split && !hasPlate && !split.children.some(child => child instanceof DeputyNameFrame))
        deputyFrame.createObject(split, { photo });
      if (!photo.children.some(child => child.objectName === "ziqiaoRobotPersonalityName")) {
        robotPersonalityName.createObject(photo, {
          photo,
          nickname: Qt.binding(() => room.robotNames[photo.playerid] ?? ""),
        });
      }
      if (!photo.children.some(child => child.objectName === "ziqiaoKingdomGuess")) {
        const badge = kingdomGuess.createObject(photo, {
          photo,
          popupParent: room,
          options: Qt.binding(() => room.playerGuessOptions(photo.playerid)),
          guesses: Qt.binding(() => room.localKingdomGuess(photo.playerid)),
        });
        badge.guessed.connect(kingdoms => room.setLocalKingdomGuess(photo.playerid, kingdoms));
      }
      if (!photo.children.some(child => child.objectName === "ziqiaoFocusedSeat"))
        focusedSeat.createObject(photo, { photo });
      const marks = photo?.picMarkArea;
      if (marks && !marks.children.some(child => child.objectName === "ziqiaoPortraitMarkTooltips"))
        markTooltips.createObject(marks);
      if (photo.markArea && !photo.children.some(child => child.objectName === "ziqiaoPortraitStatusLabels"))
        statusLabels.createObject(photo, { photo });
      if (marks && !marks.children.some(child => child.objectName === "ziqiaoEdictMark")) {
        const button = edictMark.createObject(marks, {
          count: Qt.binding(() => room.edictMarkCount(photo)),
        });
        button.clicked.connect(() => room.viewEdict(photo.playerid));
      }
      if (marks && !marks.children.some(child => child.objectName === "ziqiaoCiButton")) {
        const button = ciMark.createObject(marks, {
          cards: Qt.binding(() => room.ciCardsForDisplay(photo.playerid)),
        });
        button.clicked.connect(() => room.showInfoPopup(ciPile, {
          cardNames: Qt.binding(() => button.cards ?? []),
        }));
      }
      const area = photo?.areasSealed;
      if (!area || area.children.some(child => child.objectName === "ziqiaoDualMountRow"))
        continue;
      const defensive = area.items[area.subtypes.indexOf("defensive_ride")];
      const offensive = area.items[area.subtypes.indexOf("offensive_ride")];
      for (const slot of area.items) {
        if (slot !== defensive && slot !== offensive &&
            !slot.children.some(child => child.objectName === "ziqiaoEquipSlotLabel")) {
          equipSlotLabel.createObject(slot, { slot });
        }
      }
      if (defensive && offensive) {
        mountRow.createObject(area, {
          defensiveItem: defensive,
          offensiveItem: offensive,
          distanceLabels: Qt.binding(() => room.mountDistanceLabels),
          isDualMount: name => Lua.evaluate(`Fk.packages.ziqiao_cards.ziqiao.isDualMount(${JSON.stringify(name)})`),
        });
      }
    }
    refreshMountDistances();
  }

  Connections {
    target: room.photoModel
    function onModelDataChanged() { Qt.callLater(room.bindPhotoExtras); }
  }

  Connections {
    target: room.dataModel
    function onDeActivated() {
      room.activePromptSkip = null;
      Qt.callLater(room.refreshPileActions);
    }
    function onCardsMoved() {
      room.requestSkillStatusRefresh();
      Qt.callLater(room.bindPhotoExtras);
      Qt.callLater(room.refreshDiscard);
      Qt.callLater(room.decorateProcessingCards);
    }
    function onSeatChanged() {
      room.requestSkillStatusRefresh();
      Qt.callLater(room.bindPhotoExtras);
    }
  }

  function setVirtualPicture(card, name) {
    if (!card || !name) return;
    const picture = Lua.ev(`ClientInstance:virtualCardPicture(${JSON.stringify(name)})`);
    if (picture) card.picName = picture;
  }

  Component.onCompleted: {
    refreshSeatVisibility();
    refreshGeneralCardPresentation();
    refreshRobotNames();
    roomGeneralAppearance.watch(room);
    addCallback("ZiqiaoMoveCards", (_, data) => {
      CardMoveVisibility.moveCards(dataModel, data, Ltk.Card, Cpp.self.id, tablePile);
      room.requestSkillStatusRefresh();
    });
    addCallback("ZiqiaoGuestFactionsChanged", refreshGeneralCardPresentation);
    addCallback("ZiqiaoRobotNamesChanged", refreshRobotNames);
    addCallback("ZiqiaoYingyan", (_, data) => { yingyanBack.pending = data[0] || null; });
    yingyanBack.pending = JSON.parse(Lua.ev("json.encode(ClientInstance:getBanner('ziqiao_yingyan_pending') or false)") ?? "false");
    addCallback("ZiqiaoNewGame", () => {
      yingyanBack.pending = null;
      resetLocalKingdomGuesses();
      room.activePromptSkip = null;
    });
    addCallback("ZiqiaoPromptSkipOffer", (_, data) => {
      room.activePromptSkip = data && data.id ? data : null;
    });
    addCallback("ZiqiaoSelectionFinished", refreshSeatVisibility);
    addCallback("ZiqiaoSelectionHint", (_, data) => {
      selectionHint.cards = data[0];
      selectionHint.targets = data[1];
    });
    addCallback("ZiqiaoSkillStatusChanged", (_, data) => {
      room.requestSkillStatusRefresh();
      if (data?.viewChanged) {
        // 新视角对各座位的置牌都可能有不同的查看权限。
        skillStatusTimer.stop();
        room.flushSkillStatusRefresh();
      }
    });
    addCallback("ZiqiaoSeatStatusChanged", (_, data) => room.requestSkillStatusRefresh(data[0]));
    addCallback("ZiqiaoNativeMarkChanged", (_, data) => room.requestSkillStatusRefresh(data[0], true));
    addCallback("ZiqiaoPindianStart", () => {
      pindianDisplay.clear();
      App.showToast(Lua.tr("Pindian"));
    });
    addCallback("ZiqiaoPindianResult", (_, data) => pindianDisplay.present(data));
    addCallback("ZiqiaoDiscardChanged", () => Qt.callLater(room.refreshDiscard));
    addCallback("ZiqiaoSingleChoice", room.showSingleChoice);
    addCallback("ZiqiaoCiChanged", () => { ++room.ciRevision; });
    addCallback("ZiqiaoOwnHiddenGeneralsChanged", () => { ++room.ownHiddenGeneralsRevision; });
    addCallback("ZiqiaoPlayerDetailSkillsChanged", () => {
      ++room.playerDetailSkillsRevision;
      room.requestSkillStatusRefresh();
    });
    addCallback("ZiqiaoRefreshPrelightButtons", room.refreshPrelightButtons);
    addCallback("ZiqiaoPileActionChanged", () => Qt.callLater(room.refreshPileActions));
    addCallback("ZiqiaoOpenEdict", (_, data) => room.showEdictPanel(data[0], true));
    addCallback("ZiqiaoInitialPrelight", (_, data) => {
      const duration = Number(data[0]);
      if (duration > 0) {
        openingAnimation.duration = duration;
        openingAnimation.restart();
      }
    });
    addCallback(Command.SetCardMark, room.setCardMark);
    addCallback(Command.ShowVirtualCard, (sender, data) => {
      const previous = new Set(tablePile.cards);
      showVirtualCard(sender, data);
      for (const card of tablePile.cards) {
        if (!previous.has(card))
          setVirtualPicture(card.dataModel, card.dataModel.name);
      }
    });
    addCallback(Command.SetCardVirtName, (sender, data) => {
      dataModel.setCardVirtName(sender, data);
      const [ids, name, virtual] = data;
      for (const card of tablePile.cards) {
        const model = card.dataModel;
        if (ids.includes(virtual ? model.virtId : model.cardId))
          setVirtualPicture(model, name);
      }
    });
    if (room.okCancel?.parent && !room.okCancel.parent.children.some(child => child.objectName === "ziqiaoPromptSkipButton"))
      promptSkipButton.createObject(room.okCancel.parent);
    Qt.callLater(bindPhotoExtras);
    refreshSkillButtonLabels();
    Qt.callLater(refreshDiscard);
  }
}
