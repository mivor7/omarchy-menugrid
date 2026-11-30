import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "MenuModel.js" as MenuModel
import "MenuCatalog.js" as MenuCatalog
import "MenuIcons.js" as MenuIcons

// Unified KDE-Kickoff-inspired Application & System Launcher.
// Super+Space / Super+D / F4 / Arch button -> Centered two-pane launcher (Apps + Appearance/Tools/Settings/System + Power bar).
// Super+Escape / XF86PowerOff -> Compact focused Power menu.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  property var shell: null
  property var manifest: null

  property bool opened: false
  // "launcher" = unified two-pane window; "power" = compact Super+Escape power modal.
  property string mode: "launcher"
  property string activeSection: "apps"
  property var stack: ["apps"]
  property string sessionKey: "launcher"
  // Keyboard focus lane: "content" | "sidebar" | "power"
  property string focusPane: "content"

  property string filterText: ""
  property int selectedIndex: 0
  property int powerFocusIndex: -1

  property var menuApp: null
  property point menuPoint
  property var uninstallApp: null

  property var items: ({})
  property var itemOrder: []
  property var whenResults: ({})
  property var checkedResults: ({})
  property var disabledResults: ({})
  property bool guardsPending: false
  property var providerRows: ({})
  property int menuRevision: 0
  property int appsRevision: 0
  property double lastIconRefreshMs: 0
  property var themeIcons: ({})
  property string hostLabel: (Quickshell.env("USER") || "user")

  readonly property var appLibrary: root.shell ? root.shell.appLibrary : null
  readonly property string iconResolverPath: {
    var url = String(Qt.resolvedUrl("resolve_icons.py"))
    return url.indexOf("file://") === 0 ? url.slice(7) : url
  }

  readonly property real realDpr: {
    var monitor = Hyprland.monitorFor(panel.screen) || Hyprland.focusedMonitor
    var scale = monitor && monitor.lastIpcObject ? Number(monitor.lastIpcObject.scale) : 0
    return scale > 0 ? scale : Math.max(1, Screen.devicePixelRatio)
  }

  readonly property var sidebarSections: MenuCatalog.SIDEBAR_SECTIONS
  readonly property string currentMenu: root.stack.length > 0 ? root.stack[root.stack.length - 1] : "apps"
  readonly property bool isSearching: root.filterText.trim().length > 0
  readonly property bool isPowerModal: root.mode === "power"
  readonly property bool showingAppsGrid: !root.isPowerModal && !root.isSearching && root.currentMenu === "apps"
  readonly property bool canGoBack: root.stack.length > 1
  readonly property bool showSubHeader: !root.isPowerModal && !root.isSearching && root.canGoBack

  readonly property var powerCells: {
    var _rev = root.menuRevision
    return root.childrenOf("power").map(function(e) { return root.cellFor(e, false) })
  }

  readonly property var breadcrumbs: {
    var out = []
    for (var i = 0; i < root.stack.length; i++) {
      var id = root.stack[i]
      var entry = root.items[id]
      out.push({ depth: i, id: id, label: entry ? (entry.title || entry.label) : id })
    }
    return out
  }

  readonly property var cells: {
    if (root.isPowerModal) {
      var _r1 = root.menuRevision
      return root.powerCells
    }
    if (root.isSearching) {
      return root.searchCells(root.filterText, root.menuRevision, root.appsRevision)
    }
    if (root.currentMenu === "apps") {
      return root.appCells("", root.appsRevision)
    }
    return root.pageCells(root.currentMenu, root.menuRevision)
  }

  // ---- Layout Metrics ----
  readonly property int cornerRadius: Style.cornerRadius
  readonly property int borderWidth: 1
  readonly property int sidebarWidth: Style.space(160)
  readonly property int launcherWidth: Math.min(panel.width - Style.space(48), Style.space(720))
  readonly property int launcherHeight: Math.min(panel.height - Style.space(48), Style.space(536))
  readonly property int powerModalWidth: Style.space(340)
  readonly property int headerBarHeight: Style.space(54)
  readonly property int footerBarHeight: Style.space(46)
  readonly property int subHeaderHeight: Style.space(34)

  // Right-pane Apps 4-column grid geometry (4 full rows fit cleanly without clipping).
  readonly property int appColumns: 4
  readonly property int rightPaneInnerWidth: Math.max(Style.space(300), root.launcherWidth - root.borderWidth * 2 - root.sidebarWidth - 1 - Style.space(20))
  readonly property int appCellWidth: Math.floor(root.rightPaneInnerWidth / root.appColumns)
  readonly property int appIconSize: Style.space(44)
  readonly property int lineHeight: Math.ceil(labelMetrics.height)
  readonly property int appCellHeight: Style.space(4) + Style.space(8) + root.appIconSize + Style.space(5) + root.lineHeight * 2 + Style.space(8)

  readonly property int listRowHeight: Style.space(41)
  readonly property int listRowSpacing: Style.space(2)
  readonly property int columns: root.showingAppsGrid ? root.appColumns : 1

  Component.onCompleted: {
    var built = MenuCatalog.buildItems()
    root.items = built.items
    root.itemOrder = built.itemOrder
    root.menuRevision++
    root.evaluateGuards()
  }

  FontMetrics {
    id: labelMetrics
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: card
  }

  Connections {
    target: root.appLibrary
    function onAppsChanged() {
      root.appsRevision++
      root.refreshThemeIcons()
    }
  }

  onCellsChanged: root.settleSelection()

  // ---- Icon Resolution ----

  function refreshThemeIcons() {
    if (!iconScanProc.running) iconScanProc.running = true
  }

  function appIconSource(rawIcon) {
    var value = String(rawIcon || "")
    if (value.length === 0) return root.appLibrary ? root.appLibrary.iconSource("") : ""
    if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
    if (value.charAt(0) === "/") return Util.fileUrl(value)
    var found = root.themeIcons[value]
    if (found) return Util.fileUrl(found)
    return root.appLibrary ? root.appLibrary.iconSource(value) : ""
  }

  function symbolGlyph(symbolName) {
    return MenuIcons.symbolFor(symbolName)
  }

  // ---- Open / Close / IPC ----

  function open(payloadJson) {
    var rawMenu = "root"
    try {
      var payload = JSON.parse(payloadJson || "{}")
      if (payload && payload.menu) rawMenu = String(payload.menu)
    } catch (e) { }

    var route = MenuCatalog.resolveRoute(rawMenu)
    var targetKey = route.mode === "power"
      ? "power"
      : (route.stack.length > 1 ? route.stack.join("/") : "launcher")

    // Re-pressing the same shortcut cleanly toggles closed; pressing a different
    // shortcut (e.g., Super+Escape while launcher is open) switches directly.
    if (root.opened && targetKey === root.sessionKey) {
      root.dismiss()
      return
    }

    if (root.appLibrary) {
      var nowMs = Date.now()
      if (nowMs - root.lastIconRefreshMs > 60000) {
        root.lastIconRefreshMs = nowMs
        root.appLibrary.refreshIcons()
      }
    }
    root.menuApp = null
    root.uninstallApp = null
    root.filterText = ""
    root.mode = route.mode
    root.activeSection = route.section
    root.stack = route.stack
    root.sessionKey = targetKey
    root.focusPane = "content"
    root.powerFocusIndex = -1
    root.appsRevision++
    root.menuRevision++

    // Preload provider if route landed directly on one (e.g., fonts/kernels).
    var topId = root.stack[root.stack.length - 1]
    root.loadProvider(topId)

    root.selectedIndex = root.firstSelectableIndex(root.cells)
    pointerGate.reset()
    root.opened = true
    root.evaluateGuards()
    root.scrollToTop()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.opened = false
    root.menuApp = null
    root.uninstallApp = null
  }

  function dismiss() {
    root.opened = false
    root.menuApp = null
    root.uninstallApp = null
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "io.github.mivor7.menugrid")
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  // Read-only state & test hooks for IPC inspection.
  function state() {
    var p = card.mapToItem(null, 0, 0)
    var d = root.realDpr
    return JSON.stringify({
      opened: root.opened,
      mode: root.mode,
      section: root.activeSection,
      stack: root.stack,
      focusPane: root.focusPane,
      filter: root.filterText,
      selected: root.selectedIndex,
      count: root.cells.length,
      labels: root.cells.slice(0, 12).map(function(c) { return c.label + (c.path ? " (" + c.path + ")" : "") }),
      card: [Math.round(p.x * d), Math.round(p.y * d), Math.round(card.width * d), Math.round(card.height * d)]
    })
  }

  function testFilter(text) { root.setFilter(String(text || "")) }
  function setSection(sectionId) { root.selectSection(String(sectionId || "apps"), false) }

  // ---- Data & Search ----

  function isShown(entry) {
    return MenuModel.isVisible(root.items, root.itemOrder, root.whenResults, entry, 0)
  }

  function childrenOf(parentId) {
    var out = []
    for (var i = 0; i < root.itemOrder.length; i++) {
      var entry = root.items[root.itemOrder[i]]
      if (entry && entry.parent === parentId && root.isShown(entry)) out.push(entry)
    }
    return out
  }

  function cellFor(entry, withPath) {
    var opens = ""
    if (entry.kind === "menu") opens = entry.id
    else if (entry.kind === "link") opens = entry.target
    return {
      id: entry.id,
      symbol: entry.symbol || "",
      label: entry.label,
      path: withPath ? MenuModel.parentPathFor(root.items, entry.id) : "",
      checked: !!(entry.checked && root.checkedResults[entry.id]),
      disabled: false,
      opens: opens,
      action: entry.kind === "action" && !opens ? (entry.action || "") : "",
      appId: "",
      rawIcon: ""
    }
  }

  function appCells(query) {
    if (!root.appLibrary) return []
    var q = String(query || "").trim()
    var qLow = q.toLowerCase()
    var rows = root.appLibrary.sortedEntries(q)
    var out = []
    for (var i = 0; i < rows.length; i++) {
      var entry = rows[i].entry
      var appId = String(entry.id || "")
      if (!appId) continue
      var name = root.appLibrary.entryName(entry)
      var rank = 3
      if (qLow.length > 0) {
        var nLow = name.toLowerCase()
        if (nLow.indexOf(qLow) === 0) rank = 0
        else if (nLow.split(/\s+/).some(function(w) { return w.indexOf(qLow) === 0 })) rank = 1
        else if (nLow.indexOf(qLow) >= 0) rank = 2
      }
      out.push({
        id: "app:" + appId,
        appId: appId,
        rawIcon: String(entry.icon || ""),
        symbol: "",
        label: name,
        path: q ? "Apps" : "",
        checked: false,
        disabled: false,
        opens: "",
        action: "",
        _rank: rank,
        _order: i
      })
    }
    if (qLow.length > 0) {
      out.sort(function(a, b) { return a._rank !== b._rank ? a._rank - b._rank : a._order - b._order })
    }
    return out
  }

  function pageCells(menuId) {
    var entry = root.items[menuId]
    if (entry && entry.provider && entry.provider !== "apps") return root.providerRows[menuId] || []
    return root.childrenOf(menuId).map(function(e) { return root.cellFor(e, false) })
  }

  function searchCells(query) {
    var q = String(query || "").trim()
    if (!q) return []

    // 1. Matching apps first (feels like KDE Kickoff / Spotlight).
    var appHits = root.appCells(q)

    // 2. Matching curated Settings / Tools / Appearance / System / Power entries.
    var menuHits = []
    for (var i = 0; i < root.itemOrder.length; i++) {
      var id = root.itemOrder[i]
      if (id === "root" || id === "apps") continue
      var entry = root.items[id]
      if (!entry) continue
      if (entry.parent === "_hidden" || entry.parent === "capture_group" || entry.parent === "toggle_group") continue
      if (entry.kind === "menu" && entry.parent === "root") continue
      if (!MenuModel.matchesQuery(entry, q, root.isShown(entry))) continue
      menuHits.push({
        cell: root.cellFor(entry, true),
        score: MenuModel.searchScore(root.items, entry, q)
      })
    }
    menuHits.sort(function(a, b) { return a.score - b.score })

    var out = appHits.slice()
    for (var j = 0; j < menuHits.length; j++) out.push(menuHits[j].cell)
    return out
  }

  // ---- Dynamic Providers (fonts, kernels, languages) ----

  readonly property var providers: ({
    "fonts": {
      symbol: "text_fields",
      script: "current=$(omarchy-font-current 2>/dev/null); omarchy-font-list 2>/dev/null | while read -r f; do [[ -z $f ]] && continue; printf '%s\\t%s\\t%s\\n' \"$f\" \"$f\" \"$current\"; done",
      actionFor: function(value) { return "omarchy-font-set " + Util.shellQuote(value) }
    },
    "kernels": {
      symbol: "developer_board",
      script: "current=$(omarchy-kernel get 2>/dev/null); omarchy-kernel list 2>/dev/null | while read -r k; do [[ -z $k ]] && continue; printf '%s\\t%s\\t%s\\n' \"$k\" \"$k\" \"$current\"; done",
      actionFor: function(value) { return "omarchy-kernel set " + Util.shellQuote(value) }
    },
    "languages": {
      symbol: "translate",
      script: "current=$(omarchy-language 2>/dev/null); omarchy-language list 2>/dev/null | while IFS=$'\\t' read -r name code english; do [[ -z $code ]] && continue; printf '%s\\t%s\\t%s\\t%s\\n' \"$name\" \"$code\" \"$current\" \"$english\"; done",
      actionFor: function(value) { return "omarchy-language " + Util.shellQuote(value) }
    }
  })

  function loadProvider(menuId) {
    var entry = root.items[menuId]
    if (!entry || !entry.provider || entry.provider === "apps") return
    var spec = root.providers[entry.provider]
    if (!spec) return
    if (providerProc.running) providerProc.running = false
    providerProc.menuId = menuId
    providerProc.spec = spec
    providerProc.collected = ""
    providerProc.command = ["bash", "-c", spec.script]
    providerProc.running = true
  }

  Process {
    id: providerProc
    property string menuId: ""
    property var spec: null
    property string collected: ""
    stdout: SplitParser {
      onRead: function(data) { providerProc.collected += data + "\n" }
    }
    onExited: {
      var spec = providerProc.spec
      if (!spec) return
      var rows = []
      var lines = providerProc.collected.split("\n")
      for (var i = 0; i < lines.length; i++) {
        var parts = lines[i].split("\t")
        var raw = (parts[0] || "").trim()
        if (!raw) continue
        var value = parts[1] || raw
        var current = parts[2] || ""
        rows.push({
          id: providerProc.menuId + "." + MenuModel.slugify(value) + "." + i,
          symbol: spec.symbol || "",
          label: raw,
          path: "",
          checked: value === current,
          disabled: false,
          opens: "",
          action: spec.actionFor(value),
          appId: "",
          rawIcon: ""
        })
      }
      var next = ({})
      for (var k in root.providerRows) next[k] = root.providerRows[k]
      next[providerProc.menuId] = rows
      root.providerRows = next
      root.menuRevision++
    }
  }

  // ---- Navigation & Actions ----

  function sidebarIndexOf(sectionId) {
    for (var i = 0; i < root.sidebarSections.length; i++) {
      if (root.sidebarSections[i].id === sectionId) return i
    }
    return 0
  }

  function selectSection(sectionId, keepSidebarFocus) {
    root.menuApp = null
    root.uninstallApp = null
    root.filterText = ""
    root.powerFocusIndex = -1
    root.activeSection = sectionId
    root.stack = [sectionId]
    if (sectionId === "apps" && root.appLibrary && (Date.now() - root.lastIconRefreshMs > 60000)) {
      root.lastIconRefreshMs = Date.now()
      root.appLibrary.refreshIcons()
    }
    root.loadProvider(sectionId)
    root.selectedIndex = root.firstSelectableIndex(root.cells)
    if (!keepSidebarFocus) root.focusPane = "content"
    pointerGate.reset()
    root.scrollToTop()
  }

  function enter(menuId) {
    var entry = root.items[menuId]
    if (!entry) return
    root.menuApp = null
    root.uninstallApp = null
    root.filterText = ""
    root.powerFocusIndex = -1
    root.focusPane = "content"
    root.loadProvider(menuId)

    // Ensure left sidebar stays synced to the owning top-level section.
    var top = menuId
    var guard = 0
    while (root.items[top] && root.items[top].parent && root.items[top].parent !== "root" && root.items[top].parent !== "_hidden" && guard < 12) {
      top = root.items[top].parent
      guard++
    }
    if (root.sidebarIndexOf(top) >= 0 && root.items[top] && root.items[top].parent === "root" && top !== "power") {
      root.activeSection = top
    }

    if (root.stack.length > 0 && root.stack[0] === root.activeSection) {
      root.stack = root.stack.concat([menuId])
    } else {
      root.stack = [root.activeSection, menuId]
    }
    root.selectedIndex = root.firstSelectableIndex(root.cells)
    pointerGate.reset()
    root.scrollToTop()
  }

  function back() {
    if (root.stack.length <= 1) return false
    root.menuApp = null
    root.uninstallApp = null
    root.powerFocusIndex = -1
    root.filterText = ""
    root.stack = root.stack.slice(0, -1)
    root.selectedIndex = root.firstSelectableIndex(root.cells)
    pointerGate.reset()
    root.scrollToTop()
    return true
  }

  function goTo(depth) {
    if (depth < 0 || depth >= root.stack.length) return
    root.menuApp = null
    root.uninstallApp = null
    root.powerFocusIndex = -1
    root.filterText = ""
    root.stack = root.stack.slice(0, depth + 1)
    root.selectedIndex = root.firstSelectableIndex(root.cells)
    pointerGate.reset()
    root.scrollToTop()
  }

  function setFilter(text) {
    root.menuApp = null
    root.powerFocusIndex = -1
    root.focusPane = "content"
    root.filterText = text
    root.selectedIndex = root.firstSelectableIndex(root.cells)
    pointerGate.reset()
    root.scrollToTop()
  }

  function scrollToTop() {
    if (appGrid) appGrid.positionViewAtBeginning()
    if (contentList) contentList.positionViewAtBeginning()
    if (powerModalList) powerModalList.positionViewAtBeginning()
  }

  function scrollToSelected() {
    if (root.isPowerModal) {
      if (powerModalList) powerModalList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
    } else if (root.showingAppsGrid) {
      if (appGrid) appGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
    } else {
      if (contentList) contentList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
    }
  }

  function firstSelectableIndex(list) {
    for (var i = 0; i < list.length; i++) {
      if (list[i] && !list[i].disabled) return i
    }
    return 0
  }

  function settleSelection() {
    var list = root.cells
    if (list.length === 0) {
      root.selectedIndex = 0
      return
    }
    if (root.selectedIndex < 0 || root.selectedIndex >= list.length || (list[root.selectedIndex] && list[root.selectedIndex].disabled)) {
      root.selectedIndex = root.firstSelectableIndex(list)
    }
  }

  function moveSelection(delta) {
    var list = root.cells
    var count = list.length
    if (count === 0) return
    var target = Math.max(0, Math.min(count - 1, root.selectedIndex + delta))
    root.selectedIndex = target
    pointerGate.reset()
    root.scrollToSelected()
  }

  function moveRow(rows) {
    var list = root.cells
    var count = list.length
    if (count === 0) return
    var cols = Math.max(1, root.columns)
    var target = root.selectedIndex + rows * cols
    if (target < 0) {
      if (Math.floor(root.selectedIndex / cols) === 0) return
      target = root.selectedIndex % cols
    } else if (target >= count) {
      if (Math.floor(root.selectedIndex / cols) >= Math.floor((count - 1) / cols)) {
        // Stepping down past the last item enters the bottom Power Bar.
        if (rows > 0 && !root.isPowerModal && root.powerCells.length > 0) {
          root.focusPane = "power"
          root.powerFocusIndex = 0
          pointerGate.reset()
        }
        return
      }
      target = count - 1
    }
    root.selectedIndex = target
    pointerGate.reset()
    root.scrollToSelected()
  }

  function activateCell(index) {
    var cell = root.cells[index]
    if (!cell || cell.disabled) return
    if (cell.appId) {
      root.dismiss()
      root.appLibrary.launch(cell.appId, cell.label)
      return
    }
    if (cell.opens) root.enter(cell.opens)
    else if (cell.action) root.runAction(cell.action)
  }

  function runAction(action) {
    root.dismiss()
    if (/(^|[;&|\s'"])(omarchy-refresh-[^\s'"]+|omarchy-reinstall[^\s'"]*|omarchy-system-factory-reset|omarchy-plymouth-reset|omarchy-branding-[^\s'"]+\s+reset)\b/.test(action)) {
      Util.execArgv(["notify-send", "Protected setup", "Resetting to stock defaults is disabled on this custom Arch Linux setup."])
      return
    }
    var summon = MenuModel.summonAction(action)
    if (summon && root.shell && root.shell.summon(summon.id, summon.payload)) return
    Util.execDetached(action)
  }

  // ---- App Context Menu / Uninstall ----

  function openAppMenu(cellData, point) {
    if (!cellData || !cellData.appId) return
    root.menuApp = { appId: cellData.appId, label: cellData.label }
    root.menuPoint = point
  }

  function requestUninstall(app) {
    if (!app || !app.appId) return
    root.menuApp = null
    uninstallConfirm.selectedIndex = 1
    root.uninstallApp = app
  }

  function cancelUninstall() {
    root.uninstallApp = null
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function confirmUninstall() {
    var app = root.uninstallApp
    root.uninstallApp = null
    root.dismiss()
    if (app && app.appId && root.appLibrary)
      root.appLibrary.remove(app.appId, app.label || app.appId)
  }

  // ---- Guards & Background Processes ----

  function evaluateGuards() {
    if (guardProc.running) {
      root.guardsPending = true
      return
    }
    root.guardsPending = false
    var script = MenuModel.guardScript(root.items)
    if (!script) return
    guardProc.collected = ""
    guardProc.command = ["bash", "-c", script]
    guardProc.running = true
  }

  Process {
    id: guardProc
    property string collected: ""
    stdout: SplitParser {
      onRead: function(data) { guardProc.collected += data + "\n" }
    }
    onExited: function(exitCode, exitStatus) {
      if (exitCode === 0 && exitStatus === 0) {
        var nextWhen = ({})
        var nextChecked = ({})
        var nextDisabled = ({})
        var lines = guardProc.collected.split("\n")
        for (var i = 0; i < lines.length; i++) {
          var line = lines[i].trim()
          var colon = line.lastIndexOf(":")
          if (colon < 0) continue
          var value = line.substring(colon + 1) === "1"
          var rest = line.substring(0, colon)
          var tagAt = rest.lastIndexOf(":")
          if (tagAt < 0) continue
          var id = rest.substring(0, tagAt)
          var tag = rest.substring(tagAt + 1)
          if (tag === "w") nextWhen[id] = value
          else if (tag === "c") nextChecked[id] = value
          else if (tag === "d") nextDisabled[id] = value
        }
        root.whenResults = nextWhen
        root.checkedResults = nextChecked
        root.disabledResults = nextDisabled
        root.menuRevision++
      }
      if (root.guardsPending) Qt.callLater(function() { root.evaluateGuards() })
    }
  }

  Process {
    id: iconScanProc
    command: ["python3", "-B", root.iconResolverPath]
    running: true
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var parsed = JSON.parse(String(text || "{}"))
          if (parsed && typeof parsed === "object") root.themeIcons = parsed
        } catch (e) { }
      }
    }
  }

  FileView {
    path: "/etc/hostname"
    printErrors: false
    onLoaded: {
      var h = String(text() || "").trim()
      var u = Quickshell.env("USER") || "user"
      root.hostLabel = h ? (u + "@" + h) : u
    }
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/icons.theme"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.refreshThemeIcons()
  }

  // ---- UI ----

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "m-menugrid"

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: {
        if (root.menuApp) root.menuApp = null
        else root.dismiss()
      }
    }

    BorderSurface {
      id: card
      readonly property int powerModalHeight: {
        var count = Math.max(1, root.powerCells.length)
        var listH = count * root.listRowHeight + Math.max(0, count - 1) * root.listRowSpacing
        return Style.space(42) + Style.space(16) + listH + Style.space(32) + root.borderWidth * 2
      }
      width: root.isPowerModal ? root.powerModalWidth : root.launcherWidth
      height: root.isPowerModal ? Math.min(panel.height - Style.space(52), powerModalHeight) : root.launcherHeight
      anchors.centerIn: parent
      radius: root.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, root.borderWidth)
      padding: 0
      opacity: panel.contentRevealed ? 1.0 : 0.0
      scale: panel.contentRevealed ? 1.0 : 0.97
      Behavior on opacity { NumberAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
      Behavior on scale { NumberAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(event) {
          if (root.menuApp) {
            root.menuApp = null
            return
          }
          if (event.button === Qt.RightButton) root.back()
        }
      }

      ConfirmDialog {
        id: uninstallConfirm
        anchors.fill: parent
        opened: !!root.uninstallApp
        z: 10
        message: "Uninstall " + (root.uninstallApp ? root.uninstallApp.label : "") + "?"
        cancelText: "Cancel"
        confirmText: "Uninstall"
        background: Commons.Color.menu.background
        foreground: Commons.Color.menu.text
        scrim: Util.alpha(Commons.Color.background, 0.72)
        selectedBackground: Util.alpha(Commons.Color.accent, 0.20)
        selectedText: Commons.Color.accent
        fontFamily: Style.font.menuFamily
        cornerRadius: root.cornerRadius
        onCanceled: root.cancelUninstall()
        onConfirmed: root.confirmUninstall()
      }

      // ---- Keyboard Handler ----
      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.priority: Keys.BeforeItem

        Keys.onPressed: function(event) {
          if (root.uninstallApp) {
            if (uninstallConfirm.handleKey(event)) event.accepted = true
            return
          }

          // Ctrl+1..5 jumps straight to a sidebar section.
          if (!root.isPowerModal && (event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
            var idx = event.key - Qt.Key_1
            if (idx < root.sidebarSections.length) root.selectSection(root.sidebarSections[idx].id, false)
            event.accepted = true
            return
          }

          if (event.key === Qt.Key_Escape) {
            if (root.menuApp) root.menuApp = null
            else if (root.filterText) root.setFilter("")
            else if (root.focusPane === "power" || root.focusPane === "sidebar") {
              root.focusPane = "content"
              root.powerFocusIndex = -1
            } else if (!root.back()) root.dismiss()
          } else if (event.key === Qt.Key_Delete && root.focusPane === "content") {
            var selDel = root.cells[root.selectedIndex]
            if (selDel && selDel.appId) root.requestUninstall({ appId: selDel.appId, label: selDel.label })
            else return
          } else if (event.key === Qt.Key_Backspace && !root.filterText) {
            root.menuApp = null
            if (!root.back() && root.focusPane === "content" && !root.isPowerModal) root.focusPane = "sidebar"
          } else if (event.key === Qt.Key_W && event.modifiers === Qt.ControlModifier && root.filterText) {
            root.setFilter(root.filterText.replace(/\s+$/, "").replace(/\S+$/, ""))
          } else if (!root.isPowerModal && Util.editsFilter(event, root.filterText)) {
            root.setFilter(Util.editedFilter(event, root.filterText))
          } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            if (root.isPowerModal) {
              root.moveSelection(event.key === Qt.Key_Tab ? 1 : -1)
            } else {
              var order = ["content", "sidebar", "power"]
              var cur = order.indexOf(root.focusPane)
              var next = (cur + (event.key === Qt.Key_Tab ? 1 : 2)) % order.length
              root.focusPane = order[next]
              if (root.focusPane === "power") root.powerFocusIndex = Math.max(0, root.powerFocusIndex)
              else root.powerFocusIndex = -1
            }
          } else if (event.key === Qt.Key_Up) {
            root.menuApp = null
            if (root.focusPane === "sidebar") {
              var si = root.sidebarIndexOf(root.activeSection)
              if (si > 0) root.selectSection(root.sidebarSections[si - 1].id, true)
            } else if (root.focusPane === "power") {
              root.focusPane = "content"
              root.powerFocusIndex = -1
            } else {
              root.moveRow(-1)
            }
          } else if (event.key === Qt.Key_Down) {
            root.menuApp = null
            if (root.focusPane === "sidebar") {
              var si2 = root.sidebarIndexOf(root.activeSection)
              if (si2 < root.sidebarSections.length - 1) root.selectSection(root.sidebarSections[si2 + 1].id, true)
              else if (root.powerCells.length > 0) {
                root.focusPane = "power"
                root.powerFocusIndex = 0
              }
            } else if (root.focusPane === "power") {
              // Stay on power bar.
            } else {
              root.moveRow(1)
            }
          } else if (Util.readingKey(event) === Qt.Key_Left) {
            root.menuApp = null
            if (root.focusPane === "power") {
              if (root.powerFocusIndex > 0) root.powerFocusIndex--
            } else if (root.focusPane === "content") {
              if (root.showingAppsGrid) {
                if (root.selectedIndex % root.appColumns === 0) root.focusPane = "sidebar"
                else root.moveSelection(-1)
              } else if (!root.isPowerModal) {
                if (!root.filterText && root.canGoBack) root.back()
                else if (!root.filterText) root.focusPane = "sidebar"
              }
            }
          } else if (Util.readingKey(event) === Qt.Key_Right) {
            root.menuApp = null
            if (root.focusPane === "sidebar") {
              root.focusPane = "content"
            } else if (root.focusPane === "power") {
              if (root.powerFocusIndex < root.powerCells.length - 1) root.powerFocusIndex++
            } else if (root.focusPane === "content") {
              if (root.showingAppsGrid) {
                root.moveSelection(1)
              } else {
                var curCell = root.cells[root.selectedIndex]
                if (curCell && curCell.opens) root.enter(curCell.opens)
              }
            }
          } else if (event.key === Qt.Key_PageUp && root.focusPane === "content") {
            root.moveRow(root.showingAppsGrid ? -3 : -8)
          } else if (event.key === Qt.Key_PageDown && root.focusPane === "content") {
            root.moveRow(root.showingAppsGrid ? 3 : 8)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.menuApp = null
            if (root.focusPane === "sidebar") {
              root.focusPane = "content"
            } else if (root.focusPane === "power") {
              var pCell = root.powerCells[root.powerFocusIndex]
              if (pCell && pCell.action) root.runAction(pCell.action)
            } else {
              root.activateCell(root.selectedIndex)
            }
          } else if (!root.isPowerModal && event.text && event.text.length === 1
                     && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127
                     && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            root.setFilter(root.filterText + event.text)
          } else {
            return
          }
          event.accepted = true
        }
      }

      // =====================================================================
      // MODE 1: UNIFIED TWO-PANE LAUNCHER (KDE Kickoff Inspired)
      // =====================================================================
      Column {
        visible: !root.isPowerModal
        x: card.contentLeftInset
        y: card.contentTopInset
        width: card.width - card.contentLeftInset - card.contentRightInset
        height: card.height - card.contentTopInset - card.contentBottomInset

        // ---- Band 1: Full-width Search Header ----
        Item {
          width: parent.width
          height: root.headerBarHeight

          Rectangle {
            id: searchField
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(12)
            anchors.rightMargin: Style.space(12)
            height: Style.space(34)
            radius: Math.max(4, root.cornerRadius - 1)
            color: Util.alpha(Commons.Color.menu.text, 0.085)

            Rectangle {
              readonly property real d: root.realDpr
              width: Math.round(parent.width * d)
              height: Math.round(parent.height * d)
              scale: 1 / d
              transformOrigin: Item.TopLeft
              radius: Math.max(4, root.cornerRadius - 1) * d
              color: "transparent"
              border.width: 1
              border.color: Util.alpha(Commons.Color.menu.text, root.isSearching ? 0.28 : 0.14)
              antialiasing: true
            }

            Text {
              id: searchGlyph
              anchors.left: parent.left
              anchors.leftMargin: Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: MenuIcons.SYM.search
              color: Commons.Color.menu.text
              opacity: root.isSearching ? 0.90 : 0.50
              font.family: MenuIcons.FONT_FAMILY
              font.pixelSize: Style.space(17)
              renderType: Text.QtRendering
            }

            Item {
              anchors.left: searchGlyph.right
              anchors.leftMargin: Style.space(8)
              anchors.right: matchCount.visible ? matchCount.left : parent.right
              anchors.rightMargin: matchCount.visible ? Style.space(8) : Style.space(10)
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              clip: true

              Text {
                id: searchLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: root.filterText ? Math.max(0, parent.width - 4) : parent.width
                textFormat: Text.PlainText
                text: root.filterText || "Search apps, settings, tools…"
                color: Commons.Color.menu.text
                opacity: root.filterText ? 1 : 0.48
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.title
                font.weight: root.filterText ? Font.Medium : Font.Normal
                elide: Text.ElideRight
              }

              Rectangle {
                id: searchCaret
                visible: root.opened && root.filterText.length > 0
                x: Math.min(searchLabel.contentWidth + 1, parent.width - width)
                width: Math.max(1, Math.round(1.5 * root.realDpr) / root.realDpr)
                height: Math.round(Style.font.title * 1.15)
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: Commons.Color.accent

                SequentialAnimation on opacity {
                  running: searchCaret.visible && !Style.reduceMotion
                  loops: Animation.Infinite
                  NumberAnimation { to: 1; duration: 0 }
                  PauseAnimation { duration: 520 }
                  NumberAnimation { to: 0.15; duration: 140 }
                  PauseAnimation { duration: 420 }
                  NumberAnimation { to: 1; duration: 120 }
                }
              }
            }

            Text {
              id: matchCount
              visible: root.filterText.length > 0
              anchors.right: clearBtn.left
              anchors.rightMargin: Style.space(4)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: root.cells.length + (root.cells.length === 1 ? " match" : " matches")
              color: Commons.Color.menu.text
              opacity: 0.42
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
              font.features: ({ "tnum": 1 })
            }

            Rectangle {
              id: clearBtn
              visible: root.filterText.length > 0
              width: Style.space(22)
              height: Style.space(22)
              radius: Math.max(3, root.cornerRadius - 2)
              anchors.right: parent.right
              anchors.rightMargin: Style.space(6)
              anchors.verticalCenter: parent.verticalCenter
              color: clearArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.14) : "transparent"

              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: MenuIcons.SYM.close
                color: Commons.Color.menu.text
                opacity: clearArea.containsMouse ? 0.95 : 0.60
                font.family: MenuIcons.FONT_FAMILY
                font.pixelSize: Style.space(15)
                renderType: Text.QtRendering
              }

              MouseArea {
                id: clearArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.setFilter("")
              }
            }
          }

          // Crisp bottom header divider.
          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Util.alpha(Commons.Color.menu.text, 0.08)
          }
        }

        // ---- Band 2: Two-Pane Body (Left Sidebar | Right Content) ----
        Row {
          width: parent.width
          height: parent.height - root.headerBarHeight - root.footerBarHeight

          // Left Sidebar Navigation Rail
          Item {
            width: root.sidebarWidth
            height: parent.height

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: Style.space(10)
              spacing: Style.space(3)

              Repeater {
                model: root.sidebarSections

                Column {
                  required property var modelData
                  required property int index
                  width: parent.width
                  spacing: Style.space(8)

                  Item {
                    id: navRow
                    readonly property bool active: !root.isSearching && root.activeSection === modelData.id
                    readonly property bool focused: active && root.focusPane === "sidebar"
                    width: parent.width
                    height: Style.space(36)

                    Rectangle {
                      readonly property real d: root.realDpr
                      width: Math.floor(parent.width * d)
                      height: Math.floor(parent.height * d)
                      scale: 1 / d
                      transformOrigin: Item.TopLeft
                      radius: Math.max(4, root.cornerRadius - 1) * d
                      antialiasing: true
                      color: navRow.focused
                        ? Util.alpha(Commons.Color.accent, 0.18)
                        : (navRow.active
                            ? Util.alpha(Commons.Color.menu.text, 0.095)
                            : (navMouse.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.055) : Util.alpha(Commons.Color.menu.text, 0)))
                      border.width: 1
                      border.color: navRow.focused
                        ? Util.alpha(Commons.Color.accent, 0.48)
                        : Util.alpha(Commons.Color.accent, 0)
                      Behavior on color { ColorAnimation { duration: Style.duration(90) } }
                      Behavior on border.color { ColorAnimation { duration: Style.duration(90) } }
                    }

                    Row {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(10)
                      anchors.right: parent.right
                      anchors.rightMargin: Style.space(8)
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: Style.space(9)

                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        textFormat: Text.PlainText
                        text: root.symbolGlyph(modelData.symbol)
                        color: navRow.active ? Commons.Color.menu.text : Util.alpha(Commons.Color.menu.text, 0.72)
                        font.family: MenuIcons.FONT_FAMILY
                        font.pixelSize: Style.space(17)
                        renderType: Text.QtRendering
                      }

                      Text {
                        anchors.verticalCenter: parent.verticalCenter
                        textFormat: Text.PlainText
                        text: modelData.label
                        color: navRow.active ? Commons.Color.menu.text : Util.alpha(Commons.Color.menu.text, 0.78)
                        font.family: Style.font.menuFamily
                        font.pixelSize: Style.font.body
                        font.weight: navRow.active ? Font.Medium : Font.Normal
                        elide: Text.ElideRight
                      }
                    }

                    MouseArea {
                      id: navMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.selectSection(modelData.id, false)
                    }
                  }

                  // Clean separator between Apps and desktop Settings/Tools/System.
                  Item {
                    visible: index === 0
                    width: parent.width
                    height: Style.space(6)

                    Rectangle {
                      anchors.left: parent.left
                      anchors.right: parent.right
                      anchors.leftMargin: Style.space(6)
                      anchors.rightMargin: Style.space(6)
                      anchors.verticalCenter: parent.verticalCenter
                      height: 1
                      color: Util.alpha(Commons.Color.menu.text, 0.08)
                    }
                  }
                }
              }
            }

            // Quiet keyboard hint tucked neatly at bottom of sidebar.
            Text {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.leftMargin: Style.space(14)
              anchors.rightMargin: Style.space(10)
              anchors.bottomMargin: Style.space(10)
              textFormat: Text.PlainText
              text: root.isSearching
                ? "Esc to clear\nsearch"
                : (root.showingAppsGrid ? "Right-click app\nfor options" : (root.canGoBack ? "← or Backspace\nto go back" : "Type anywhere\nto search"))
              color: Commons.Color.menu.text
              opacity: 0.32
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
              lineHeight: 1.3
            }
          }

          // Vertical Pane Divider
          Rectangle {
            width: 1
            height: parent.height
            color: Util.alpha(Commons.Color.menu.text, 0.08)
          }

          // Right Content Pane
          Item {
            id: rightPane
            width: parent.width - root.sidebarWidth - 1
            height: parent.height

            // Inline Submenu Breadcrumb Header (only inside nested submenus).
            Item {
              id: subHeader
              visible: root.showSubHeader
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              height: root.showSubHeader ? root.subHeaderHeight : 0

              Row {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)

                Rectangle {
                  width: Style.space(24)
                  height: Style.space(24)
                  radius: Math.max(3, root.cornerRadius - 2)
                  anchors.verticalCenter: parent.verticalCenter
                  color: subBackArea.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.12) : "transparent"

                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: MenuIcons.SYM.arrow_back
                    color: Commons.Color.menu.text
                    opacity: subBackArea.containsMouse ? 1.0 : 0.72
                    font.family: MenuIcons.FONT_FAMILY
                    font.pixelSize: Style.space(16)
                    renderType: Text.QtRendering
                  }

                  MouseArea {
                    id: subBackArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.back()
                  }
                }

                Repeater {
                  model: root.breadcrumbs

                  Row {
                    required property var modelData
                    required property int index
                    readonly property bool isLast: index === root.breadcrumbs.length - 1
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(2)

                    Text {
                      visible: index > 0
                      anchors.verticalCenter: parent.verticalCenter
                      textFormat: Text.PlainText
                      text: MenuIcons.SYM.chevron_right
                      color: Commons.Color.menu.text
                      opacity: 0.34
                      font.family: MenuIcons.FONT_FAMILY
                      font.pixelSize: Style.space(14)
                      renderType: Text.QtRendering
                    }

                    Rectangle {
                      anchors.verticalCenter: parent.verticalCenter
                      width: crumbText.implicitWidth + Style.space(8)
                      height: Style.space(22)
                      radius: Math.max(3, root.cornerRadius - 2)
                      color: !isLast && crumbMouse.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.10) : "transparent"

                      Text {
                        id: crumbText
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: modelData.label
                        color: Commons.Color.menu.text
                        opacity: isLast ? 0.94 : (crumbMouse.containsMouse ? 0.92 : 0.52)
                        font.family: Style.font.menuFamily
                        font.pixelSize: Style.font.bodySmall
                        font.weight: isLast ? Font.Medium : Font.Normal
                      }

                      MouseArea {
                        id: crumbMouse
                        anchors.fill: parent
                        enabled: !isLast
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.goTo(modelData.depth)
                      }
                    }
                  }
                }
              }

              Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Util.alpha(Commons.Color.menu.text, 0.07)
              }
            }

            // Content Viewport (Apps 4-col Grid OR Settings/Tools/System/Search List)
            Item {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: subHeader.bottom
              anchors.bottom: parent.bottom
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              anchors.topMargin: Style.space(8)
              anchors.bottomMargin: Style.space(8)

              // ---- View A: Apps Icon Grid ----
              GridView {
                id: appGrid
                visible: root.showingAppsGrid
                anchors.fill: parent
                model: root.showingAppsGrid ? root.cells : []
                clip: true
                cellWidth: Math.floor(width / root.appColumns)
                cellHeight: root.appCellHeight
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                  id: appTile
                  required property int index
                  required property var modelData
                  readonly property bool selected: root.focusPane === "content" && index === root.selectedIndex
                  readonly property bool hasAppIcon: appImg.status !== Image.Error && String(appImg.source).length > 0

                  width: appGrid.cellWidth
                  height: appGrid.cellHeight

                  Rectangle {
                    id: appHighlight
                    readonly property real d: root.realDpr
                    readonly property real padX: Style.space(4)
                    readonly property real padY: Style.space(2)
                    readonly property real boxH: Math.min(parent.height - padY * 2,
                      Style.space(8) + appSquircle.height + Style.space(5) + Math.ceil(appLabel.contentHeight) + Style.space(8))
                    x: Math.round(padX * d) / d
                    y: Math.round(padY * d) / d
                    width: Math.floor((parent.width - padX * 2) * d)
                    height: Math.floor(boxH * d)
                    scale: 1 / d
                    transformOrigin: Item.TopLeft
                    radius: root.cornerRadius * d
                    antialiasing: true
                    color: Util.alpha(Commons.Color.accent, 0.18)
                    border.width: 1
                    border.color: Util.alpha(Commons.Color.accent, 0.48)
                    opacity: appTile.selected ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Style.duration(95); easing.type: Easing.OutCubic } }
                  }

                  Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.round((Style.space(2) + Style.space(8)) * root.realDpr) / root.realDpr
                    width: parent.width - Style.space(16)
                    spacing: Style.space(5)

                    // Uniform frosted dark-glass squircle tile + high-res icon.
                    Item {
                      id: appSquircle
                      anchors.horizontalCenter: parent.horizontalCenter
                      width: root.appIconSize
                      height: root.appIconSize

                      Rectangle {
                        readonly property real d: root.realDpr
                        width: Math.floor(parent.width * d)
                        height: Math.floor(parent.height * d)
                        scale: 1 / d
                        transformOrigin: Item.TopLeft
                        radius: Math.round(parent.width * 0.24 * d)
                        antialiasing: true
                        color: Util.alpha(Commons.Color.menu.text, appTile.selected ? 0.055 : 0.048)
                        border.width: 1
                        border.color: Util.alpha(Commons.Color.menu.text, appTile.selected ? 0.11 : 0.095)
                      }

                      Rectangle {
                        id: appIconMask
                        anchors.centerIn: parent
                        width: appImg.width
                        height: appImg.height
                        radius: Math.round(width * 0.21)
                        color: "black"
                        antialiasing: true
                        visible: false
                        layer.enabled: true
                        layer.textureSize: Qt.size(Math.ceil(width * root.realDpr), Math.ceil(height * root.realDpr))
                      }

                      Image {
                        id: appImg
                        visible: appTile.hasAppIcon
                        anchors.centerIn: parent
                        width: Math.round(appSquircle.width * 0.72)
                        height: width
                        sourceSize: Qt.size(Math.ceil(width * root.realDpr * 2), Math.ceil(height * root.realDpr * 2))
                        source: root.appIconSource(appTile.modelData.rawIcon)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        layer.enabled: appTile.hasAppIcon
                        layer.textureSize: Qt.size(Math.ceil(width * root.realDpr), Math.ceil(height * root.realDpr))
                        layer.effect: MultiEffect {
                          maskEnabled: true
                          maskSource: appIconMask
                          maskThresholdMin: 0.4
                          maskSpreadAtMin: 0.35
                        }
                      }

                      Text {
                        visible: !appTile.hasAppIcon
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: MenuIcons.SYM.grid_view
                        color: Commons.Color.menu.text
                        opacity: 0.78
                        font.family: MenuIcons.FONT_FAMILY
                        font.pixelSize: Style.space(22)
                        renderType: Text.QtRendering
                      }
                    }

                    Text {
                      id: appLabel
                      width: parent.width
                      textFormat: Text.PlainText
                      text: appTile.modelData.label || ""
                      color: appTile.selected ? Commons.Color.menu.text : Util.alpha(Commons.Color.menu.text, 0.88)
                      font.family: Style.font.menuFamily
                      font.pixelSize: Style.font.body
                      font.weight: appTile.selected ? Font.Medium : Font.Normal
                      horizontalAlignment: Text.AlignHCenter
                      elide: Text.ElideRight
                      maximumLineCount: 2
                      wrapMode: Text.Wrap
                    }
                  }

                  MouseArea {
                    id: appTileMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPositionChanged: function(mouse) {
                      if (pointerGate.moved(appTileMouse, mouse)) {
                        root.focusPane = "content"
                        root.powerFocusIndex = -1
                        root.selectedIndex = appTile.index
                      }
                    }
                    onClicked: function(event) {
                      if (event.button === Qt.RightButton) {
                        root.focusPane = "content"
                        root.selectedIndex = appTile.index
                        root.openAppMenu(appTile.modelData, appTileMouse.mapToItem(panel.contentItem, event.x, event.y))
                      } else {
                        if (root.menuApp) {
                          root.menuApp = null
                          return
                        }
                        root.activateCell(appTile.index)
                      }
                    }
                  }
                }
              }

              // ---- View B: Settings / Tools / System / Global Search List ----
              ListView {
                id: contentList
                visible: !root.showingAppsGrid
                anchors.fill: parent
                model: !root.showingAppsGrid && !root.isPowerModal ? root.cells : []
                clip: true
                spacing: root.listRowSpacing
                boundsBehavior: Flickable.StopAtBounds

                delegate: MenuListRow {
                  width: contentList.width
                  selected: root.focusPane === "content" && index === root.selectedIndex
                  onHovered: {
                    root.focusPane = "content"
                    root.powerFocusIndex = -1
                    root.selectedIndex = index
                  }
                  onActivated: root.activateCell(index)
                  onContextRequested: function(pt) {
                    if (modelData.appId) {
                      root.focusPane = "content"
                      root.selectedIndex = index
                      root.openAppMenu(modelData, pt)
                    } else {
                      root.back()
                    }
                  }
                }
              }

              // Shared Slim Scrollbar
              Rectangle {
                readonly property var activeView: root.showingAppsGrid ? appGrid : contentList
                readonly property bool scrollable: activeView.contentHeight > activeView.height + 1
                readonly property real thumbH: Math.min(activeView.height, Math.max(Style.space(24), activeView.visibleArea.heightRatio * activeView.height))
                readonly property real maxY: Math.max(0, activeView.height - thumbH)
                readonly property real scrollFrac: activeView.contentHeight > activeView.height
                  ? Math.max(0, Math.min(1, activeView.contentY / (activeView.contentHeight - activeView.height)))
                  : 0
                visible: scrollable
                anchors.right: parent.right
                anchors.rightMargin: -Style.space(6)
                width: 3
                radius: 1.5
                y: scrollFrac * maxY
                height: thumbH
                color: Commons.Color.menu.text
                opacity: activeView.moving ? 0.55 : 0.24
                Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }
              }

              // Empty State
              Text {
                anchors.centerIn: parent
                visible: root.cells.length === 0
                textFormat: Text.PlainText
                text: root.filterText
                  ? ("Nothing matches \"" + root.filterText + "\"")
                  : (providerProc.running ? "Loading…" : "No items")
                color: Commons.Color.menu.text
                opacity: 0.55
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
              }
            }
          }
        }

        // ---- Band 3: Bottom Footer Bar (User Badge + 1-Click Power Strip) ----
        Item {
          width: parent.width
          height: root.footerBarHeight

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: Util.alpha(Commons.Color.menu.text, 0.08)
          }

          // Left: subtle user@host identity (classic KDE Kickoff touch).
          Row {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: MenuIcons.SYM.account_circle
              color: Commons.Color.menu.text
              opacity: 0.48
              font.family: MenuIcons.FONT_FAMILY
              font.pixelSize: Style.space(16)
              renderType: Text.QtRendering
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: root.hostLabel
              color: Commons.Color.menu.text
              opacity: 0.52
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          // Right: 1-Click Power Actions.
          Row {
            anchors.right: parent.right
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(5)

            Repeater {
              model: root.powerCells

              Item {
                id: pwrPill
                required property var modelData
                required property int index
                readonly property bool focused: (root.focusPane === "power" && root.powerFocusIndex === index) || pwrArea.containsMouse
                readonly property bool dangerous: modelData.id === "power.shutdown" || modelData.id === "power.reboot"
                readonly property color tint: dangerous ? Commons.Color.urgent : Commons.Color.accent
                width: pwrContent.implicitWidth + Style.space(14)
                height: Style.space(28)

                Rectangle {
                  readonly property real d: root.realDpr
                  width: Math.floor(parent.width * d)
                  height: Math.floor(parent.height * d)
                  scale: 1 / d
                  transformOrigin: Item.TopLeft
                  radius: Math.max(4, root.cornerRadius - 1) * d
                  antialiasing: true
                  color: pwrPill.focused
                    ? Util.alpha(pwrPill.tint, 0.18)
                    : Util.alpha(Commons.Color.menu.text, 0.04)
                  border.width: 1
                  border.color: pwrPill.focused
                    ? Util.alpha(pwrPill.tint, 0.50)
                    : Util.alpha(Commons.Color.menu.text, 0.085)
                  Behavior on color { ColorAnimation { duration: Style.duration(90) } }
                  Behavior on border.color { ColorAnimation { duration: Style.duration(90) } }
                }

                Row {
                  id: pwrContent
                  anchors.centerIn: parent
                  spacing: Style.space(4)

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: root.symbolGlyph(pwrPill.modelData.symbol)
                    color: pwrPill.focused && pwrPill.dangerous ? Commons.Color.urgent : Commons.Color.menu.text
                    opacity: pwrPill.focused ? 1.0 : 0.72
                    font.family: MenuIcons.FONT_FAMILY
                    font.pixelSize: Style.space(14)
                    renderType: Text.QtRendering
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: pwrPill.modelData.label
                    color: pwrPill.focused && pwrPill.dangerous ? Commons.Color.urgent : Commons.Color.menu.text
                    opacity: pwrPill.focused ? 0.98 : 0.76
                    font.family: Style.font.menuFamily
                    font.pixelSize: Style.font.bodySmall
                    font.weight: pwrPill.focused ? Font.Medium : Font.Normal
                  }
                }

                MouseArea {
                  id: pwrArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (pwrPill.modelData.action) root.runAction(pwrPill.modelData.action)
                }
              }
            }
          }
        }
      }

      // =====================================================================
      // MODE 2: COMPACT FOCUSED POWER MENU (Super+Escape / XF86PowerOff)
      // =====================================================================
      Column {
        visible: root.isPowerModal
        x: card.contentLeftInset
        y: card.contentTopInset
        width: card.width - card.contentLeftInset - card.contentRightInset
        height: card.height - card.contentTopInset - card.contentBottomInset

        Item {
          width: parent.width
          height: Style.space(42)

          Row {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: MenuIcons.SYM.power_settings_new
              color: Commons.Color.menu.text
              opacity: 0.78
              font.family: MenuIcons.FONT_FAMILY
              font.pixelSize: Style.space(17)
              renderType: Text.QtRendering
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Power"
              color: Commons.Color.menu.text
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.title
              font.weight: Font.Medium
            }
          }

          Text {
            anchors.right: parent.right
            anchors.rightMargin: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.hostLabel
            color: Commons.Color.menu.text
            opacity: 0.42
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Util.alpha(Commons.Color.menu.text, 0.08)
          }
        }

        Item {
          width: parent.width
          height: parent.height - Style.space(42) - Style.space(32)

          ListView {
            id: powerModalList
            anchors.fill: parent
            anchors.margins: Style.space(8)
            model: root.isPowerModal ? root.powerCells : []
            clip: true
            spacing: root.listRowSpacing
            boundsBehavior: Flickable.StopAtBounds

            delegate: MenuListRow {
              width: powerModalList.width
              selected: index === root.selectedIndex
              dangerous: modelData.id === "power.shutdown" || modelData.id === "power.reboot"
              onHovered: root.selectedIndex = index
              onActivated: root.activateCell(index)
              onContextRequested: function() { root.dismiss() }
            }
          }
        }

        Item {
          width: parent.width
          height: Style.space(32)

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: Util.alpha(Commons.Color.menu.text, 0.08)
          }

          Text {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "↵ Select  ·  Esc Close"
            color: Commons.Color.menu.text
            opacity: 0.40
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
        }
      }
    }

    // ---- Right-click Context Menu for App Tiles (Open / Uninstall) ----
    BorderSurface {
      id: appContextMenu
      visible: !!root.menuApp && !root.uninstallApp
      z: 20
      width: Math.max(Style.space(156), appMenuOpen.implicitWidth, appMenuUninstall.implicitWidth) + padding * 2 + root.borderWidth * 2
      height: appMenuColumn.implicitHeight + padding * 2 + root.borderWidth * 2
      x: Math.max(Style.gapsOut, Math.min(root.menuPoint.x, panel.width - width - Style.gapsOut))
      y: Math.max(Style.gapsOut, Math.min(root.menuPoint.y, panel.height - height - Style.gapsOut))
      radius: root.cornerRadius
      color: Commons.Color.popups.background
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, root.borderWidth)
      padding: Style.spacing.sm

      Column {
        id: appMenuColumn
        x: appContextMenu.contentLeftInset
        y: appContextMenu.contentTopInset
        width: appContextMenu.width - appContextMenu.contentLeftInset - appContextMenu.contentRightInset
        spacing: Style.space(2)

        AppMenuRow {
          id: appMenuOpen
          label: "Open"
          glyph: MenuIcons.SYM.chevron_right
          onTriggered: {
            var app = root.menuApp
            root.dismiss()
            if (app && app.appId && root.appLibrary) root.appLibrary.launch(app.appId, app.label)
          }
        }

        AppMenuRow {
          id: appMenuUninstall
          label: "Uninstall"
          glyph: MenuIcons.SYM.delete
          destructive: true
          onTriggered: root.requestUninstall(root.menuApp)
        }
      }
    }
  }

  // ---- Reusable Spotlight List Row ----
  component MenuListRow: Item {
    id: rowItem
    required property int index
    required property var modelData
    property bool selected: false
    property bool dangerous: false
    signal hovered()
    signal activated()
    signal contextRequested(point pt)

    readonly property bool isApp: !!(modelData.appId && String(modelData.appId).length)
    readonly property bool hasAppIcon: isApp && rowAppImg.status !== Image.Error && String(rowAppImg.source).length > 0
    readonly property color tint: dangerous ? Commons.Color.urgent : Commons.Color.accent

    height: root.listRowHeight

    Rectangle {
      readonly property real d: root.realDpr
      x: Math.round(1 * d) / d
      y: 0
      width: Math.floor((parent.width - 2) * d)
      height: Math.floor(parent.height * d)
      scale: 1 / d
      transformOrigin: Item.TopLeft
      radius: Math.max(4, root.cornerRadius - 1) * d
      antialiasing: true
      color: Util.alpha(rowItem.tint, 0.18)
      border.width: 1
      border.color: Util.alpha(rowItem.tint, 0.48)
      opacity: rowItem.selected ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(85); easing.type: Easing.OutCubic } }
    }

    // Left: 28x28 dark-glass squircle icon badge.
    Item {
      id: rowBadge
      anchors.left: parent.left
      anchors.leftMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(28)
      height: Style.space(28)

      Rectangle {
        readonly property real d: root.realDpr
        width: Math.floor(parent.width * d)
        height: Math.floor(parent.height * d)
        scale: 1 / d
        transformOrigin: Item.TopLeft
        radius: Math.round(parent.width * 0.25 * d)
        antialiasing: true
        color: Util.alpha(Commons.Color.menu.text, rowItem.selected ? 0.065 : 0.05)
        border.width: 1
        border.color: Util.alpha(Commons.Color.menu.text, rowItem.selected ? 0.12 : 0.095)
      }

      Rectangle {
        id: rowIconMask
        anchors.centerIn: parent
        width: rowAppImg.width
        height: rowAppImg.height
        radius: Math.round(width * 0.21)
        color: "black"
        antialiasing: true
        visible: false
        layer.enabled: true
        layer.textureSize: Qt.size(Math.ceil(width * root.realDpr), Math.ceil(height * root.realDpr))
      }

      Image {
        id: rowAppImg
        visible: rowItem.hasAppIcon
        anchors.centerIn: parent
        width: Math.round(rowBadge.width * 0.74)
        height: width
        sourceSize: Qt.size(Math.ceil(width * root.realDpr * 2), Math.ceil(height * root.realDpr * 2))
        source: rowItem.isApp ? root.appIconSource(rowItem.modelData.rawIcon) : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
        layer.enabled: rowItem.hasAppIcon
        layer.textureSize: Qt.size(Math.ceil(width * root.realDpr), Math.ceil(height * root.realDpr))
        layer.effect: MultiEffect {
          maskEnabled: true
          maskSource: rowIconMask
          maskThresholdMin: 0.4
          maskSpreadAtMin: 0.35
        }
      }

      Text {
        visible: !rowItem.hasAppIcon
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: rowItem.isApp ? MenuIcons.SYM.grid_view : root.symbolGlyph(rowItem.modelData.symbol)
        color: rowItem.selected && rowItem.dangerous ? Commons.Color.urgent : Commons.Color.menu.text
        opacity: rowItem.selected ? 1.0 : 0.85
        font.family: MenuIcons.FONT_FAMILY
        font.pixelSize: Style.space(16)
        renderType: Text.QtRendering
      }
    }

    // Middle: Label + quiet path hint on search matches.
    Row {
      anchors.left: rowBadge.right
      anchors.leftMargin: Style.space(10)
      anchors.right: rowTrail.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(8)
      clip: true

      Text {
        id: rowLbl
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: rowItem.modelData.label || ""
        color: rowItem.selected && rowItem.dangerous ? Commons.Color.urgent : (rowItem.selected ? Commons.Color.menu.text : Util.alpha(Commons.Color.menu.text, 0.90))
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
        font.weight: rowItem.selected ? Font.Medium : Font.Normal
        elide: Text.ElideRight
        width: rowPath.visible ? Math.min(implicitWidth, parent.width * 0.60) : parent.width
      }

      Text {
        id: rowPath
        visible: !!root.filterText && !!rowItem.modelData.path
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: rowItem.modelData.path || ""
        color: Commons.Color.menu.text
        opacity: 0.44
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.bodySmall
        elide: Text.ElideRight
        width: Math.max(0, parent.width - rowLbl.width - parent.spacing)
      }
    }

    // Right: Checkmark or submenu chevron.
    Row {
      id: rowTrail
      anchors.right: parent.right
      anchors.rightMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(6)

      Text {
        visible: !!rowItem.modelData.checked
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: MenuIcons.SYM.check
        color: Commons.Color.accent
        font.family: MenuIcons.FONT_FAMILY
        font.pixelSize: Style.space(16)
        renderType: Text.QtRendering
      }

      Text {
        visible: !!rowItem.modelData.opens
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: MenuIcons.SYM.chevron_right
        color: Commons.Color.menu.text
        opacity: rowItem.selected ? 0.85 : 0.36
        font.family: MenuIcons.FONT_FAMILY
        font.pixelSize: Style.space(17)
        renderType: Text.QtRendering
      }
    }

    MouseArea {
      id: rowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onPositionChanged: function(mouse) {
        if (pointerGate.moved(rowMouse, mouse)) rowItem.hovered()
      }
      onClicked: function(event) {
        if (event.button === Qt.RightButton) {
          rowItem.contextRequested(rowMouse.mapToItem(panel.contentItem, event.x, event.y))
        } else {
          rowItem.activated()
        }
      }
    }
  }

  component AppMenuRow: Rectangle {
    id: row
    property string label: ""
    property string glyph: ""
    property bool destructive: false
    signal triggered()

    implicitWidth: rowContent.implicitWidth + Style.spacing.controlPaddingX * 2
    width: parent ? parent.width : implicitWidth
    height: Style.spacing.popupRowHeight
    radius: Math.max(4, root.cornerRadius - 2)
    color: appRowMouse.containsMouse
      ? (row.destructive ? Util.alpha(Commons.Color.urgent, 0.18) : Util.alpha(Commons.Color.menu.text, 0.12))
      : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(90) } }

    Row {
      id: rowContent
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      anchors.leftMargin: Style.spacing.controlPaddingX
      spacing: Style.space(8)

      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: row.glyph
        color: row.destructive && appRowMouse.containsMouse ? Commons.Color.urgent : Commons.Color.popups.text
        opacity: appRowMouse.containsMouse ? 1.0 : 0.78
        font.family: MenuIcons.FONT_FAMILY
        font.pixelSize: Style.space(16)
        renderType: Text.QtRendering
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: row.label
        color: row.destructive && appRowMouse.containsMouse ? Commons.Color.urgent : Commons.Color.popups.text
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }
    }

    MouseArea {
      id: appRowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: row.triggered()
    }
  }
}
