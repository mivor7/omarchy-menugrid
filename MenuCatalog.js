// Clean, properly categorized desktop menu catalog for the Arch menu.
// No bloated Install/Remove subcategories; Date & Time and Passwords live in Settings;
// Service Restarts, Kernel, Firmware, and System Update live in System.

var SIDEBAR_SECTIONS = [
  { id: "apps",       label: "Apps",       symbol: "grid_view" },
  { id: "appearance", label: "Appearance", symbol: "palette" },
  { id: "tools",      label: "Tools",      symbol: "build" },
  { id: "settings",   label: "Settings",   symbol: "settings" },
  { id: "system_ops", label: "System",     symbol: "computer" }
]

// Maps external summon payloads (from ~/.config/hypr/bindings.lua or bar button)
// onto either a sidebar section or a focused direct view.
var ROUTE_MAP = {
  "root":                         { mode: "launcher", section: "apps",       stack: ["apps"] },
  "apps":                         { mode: "launcher", section: "apps",       stack: ["apps"] },
  "appearance":                   { mode: "launcher", section: "appearance", stack: ["appearance"] },
  "tools":                        { mode: "launcher", section: "tools",      stack: ["tools"] },
  "settings":                     { mode: "launcher", section: "settings",   stack: ["settings"] },
  "setup":                        { mode: "launcher", section: "settings",   stack: ["settings"] },
  "system_ops":                   { mode: "launcher", section: "system_ops", stack: ["system_ops"] },
  "update":                       { mode: "launcher", section: "system_ops", stack: ["system_ops"] },
  "system":                       { mode: "power",    section: "power",      stack: ["power"] },
  "power":                        { mode: "power",    section: "power",      stack: ["power"] },
  "power-menu":                   { mode: "power",    section: "power",      stack: ["power"] },
  "trigger":                      { mode: "launcher", section: "tools",      stack: ["tools"] },
  "trigger.capture":              { mode: "launcher", section: "tools",      stack: ["tools", "capture_group"] },
  "trigger.capture.screenrecord": { mode: "launcher", section: "tools",      stack: ["tools", "tools.screenrecord"] },
  "trigger.toggle":               { mode: "launcher", section: "tools",      stack: ["tools", "toggle_group"] },
  "trigger.share":                { mode: "launcher", section: "tools",      stack: ["tools", "tools.share"] },
  "trigger.hardware":             { mode: "launcher", section: "settings",   stack: ["settings", "settings.hardware"] }
}

function buildItems() {
  var list = [
    // ---- Top-level sections ----
    { id: "apps",       parent: "root", kind: "menu", label: "Apps",       symbol: "grid_view", provider: "apps" },
    { id: "appearance", parent: "root", kind: "menu", label: "Appearance", symbol: "palette" },
    { id: "tools",      parent: "root", kind: "menu", label: "Tools",      symbol: "build" },
    { id: "settings",   parent: "root", kind: "menu", label: "Settings",   symbol: "settings" },
    { id: "system_ops", parent: "root", kind: "menu", label: "System",     symbol: "computer" },
    { id: "power",      parent: "root", kind: "menu", label: "Power",      symbol: "power_settings_new" },

    // ---- Appearance ----
    {
      id: "appearance.wallpaper", parent: "appearance", kind: "action",
      label: "Wallpaper", symbol: "wallpaper", aliases: ["background", "theme", "wallpaper"],
      action: "background=$(omarchy-theme-bg-switcher); [[ -n $background ]] && omarchy-theme-bg-set \"$background\""
    },
    {
      id: "appearance.wallpaper-folder", parent: "appearance", kind: "action",
      label: "Wallpaper Folder", symbol: "folder", aliases: ["wp", "pictures", "wallpapers"],
      action: "uwsm-app -- nautilus \"$(xdg-user-dir PICTURES)\""
    },
    {
      id: "appearance.top-bar", parent: "appearance", kind: "menu",
      label: "Menu Bar", symbol: "dock_to_bottom", aliases: ["bar", "topbar", "panel"]
    },
    {
      id: "appearance.top-bar.hide", parent: "appearance.top-bar", kind: "action",
      label: "Hide Bar", symbol: "visibility_off",
      when: "! omarchy-toggle-enabled bar-off",
      action: "omarchy-toggle-bar"
    },
    {
      id: "appearance.top-bar.show", parent: "appearance.top-bar", kind: "action",
      label: "Show Bar", symbol: "visibility",
      when: "omarchy-toggle-enabled bar-off",
      action: "omarchy-toggle-bar"
    },
    {
      id: "appearance.top-bar.position", parent: "appearance.top-bar", kind: "menu",
      label: "Bar Position", symbol: "dock_to_bottom"
    },
    { id: "appearance.top-bar.position.top",    parent: "appearance.top-bar.position", kind: "action", label: "Top",    symbol: "dock_to_bottom", checked: "[[ $(omarchy-bar position) == \"top\" ]]",    action: "omarchy-bar position top" },
    { id: "appearance.top-bar.position.bottom", parent: "appearance.top-bar.position", kind: "action", label: "Bottom", symbol: "dock_to_bottom", checked: "[[ $(omarchy-bar position) == \"bottom\" ]]", action: "omarchy-bar position bottom" },
    { id: "appearance.top-bar.position.left",   parent: "appearance.top-bar.position", kind: "action", label: "Left",   symbol: "dock_to_bottom", checked: "[[ $(omarchy-bar position) == \"left\" ]]",   action: "omarchy-bar position left" },
    { id: "appearance.top-bar.position.right",  parent: "appearance.top-bar.position", kind: "action", label: "Right",  symbol: "dock_to_bottom", checked: "[[ $(omarchy-bar position) == \"right\" ]]",  action: "omarchy-bar position right" },

    {
      id: "appearance.top-bar.background", parent: "appearance.top-bar", kind: "menu",
      label: "Bar Style", symbol: "blur_on"
    },
    { id: "appearance.top-bar.background.opaque", parent: "appearance.top-bar.background", kind: "action", label: "Opaque", symbol: "blur_on", checked: "[[ $(omarchy-bar background) == \"opaque\" ]]", action: "omarchy-bar background opaque" },
    { id: "appearance.top-bar.background.glassy", parent: "appearance.top-bar.background", kind: "action", label: "Glassy", symbol: "blur_on", checked: "[[ $(omarchy-bar background) == \"glassy\" ]]", action: "omarchy-bar background glassy" },
    { id: "appearance.top-bar.background.clear",  parent: "appearance.top-bar.background", kind: "action", label: "Clear",  symbol: "blur_on", checked: "[[ $(omarchy-bar background) == \"none\" ]]",   action: "omarchy-bar background none" },

    {
      id: "appearance.top-bar.battery-on", parent: "appearance.top-bar", kind: "action",
      label: "Show Battery %", symbol: "bolt",
      when: "omarchy-hw-laptop && [[ $(omarchy-bar get omarchy.power showPercentage) != true ]]",
      action: "omarchy-shell omarchy.power togglePercentage"
    },
    {
      id: "appearance.top-bar.battery-off", parent: "appearance.top-bar", kind: "action",
      label: "Hide Battery %", symbol: "bolt",
      when: "omarchy-hw-laptop && [[ $(omarchy-bar get omarchy.power showPercentage) == true ]]",
      action: "omarchy-shell omarchy.power togglePercentage"
    },
    {
      id: "appearance.top-bar.clock", parent: "appearance.top-bar", kind: "menu",
      label: "Clock Format", symbol: "schedule"
    },
    { id: "appearance.top-bar.clock.sunday-24h",         parent: "appearance.top-bar.clock", kind: "action", label: "Sunday 14:30",          symbol: "schedule", when: "[[ $(omarchy-bar position) != \"left\" && $(omarchy-bar position) != \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock format) == \"dddd HH:mm\" ]]",           action: "omarchy-bar set omarchy.clock format \"dddd HH:mm\"" },
    { id: "appearance.top-bar.clock.sunday-12h",         parent: "appearance.top-bar.clock", kind: "action", label: "Sunday 2:30 PM",        symbol: "schedule", when: "[[ $(omarchy-bar position) != \"left\" && $(omarchy-bar position) != \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock format) == \"dddd h:mm AP\" ]]",         action: "omarchy-bar set omarchy.clock format \"dddd h:mm AP\"" },
    { id: "appearance.top-bar.clock.sunday-seconds-24h", parent: "appearance.top-bar.clock", kind: "action", label: "Sunday 14:30:05",       symbol: "schedule", when: "[[ $(omarchy-bar position) != \"left\" && $(omarchy-bar position) != \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock format) == \"dddd HH:mm:ss\" ]]",        action: "omarchy-bar set omarchy.clock format \"dddd HH:mm:ss\"" },
    { id: "appearance.top-bar.clock.time-24h",           parent: "appearance.top-bar.clock", kind: "action", label: "14:30",                 symbol: "schedule", when: "[[ $(omarchy-bar position) != \"left\" && $(omarchy-bar position) != \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock format) == \"HH:mm\" ]]",                action: "omarchy-bar set omarchy.clock format \"HH:mm\"" },
    { id: "appearance.top-bar.clock.time-12h",           parent: "appearance.top-bar.clock", kind: "action", label: "2:30 PM",               symbol: "schedule", when: "[[ $(omarchy-bar position) != \"left\" && $(omarchy-bar position) != \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock format) == \"h:mm AP\" ]]",              action: "omarchy-bar set omarchy.clock format \"h:mm AP\"" },
    { id: "appearance.top-bar.clock.date-24h",           parent: "appearance.top-bar.clock", kind: "action", label: "Sun 3 May 14:30",       symbol: "schedule", when: "[[ $(omarchy-bar position) != \"left\" && $(omarchy-bar position) != \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock format) == \"ddd d MMM HH:mm\" ]]",      action: "omarchy-bar set omarchy.clock format \"ddd d MMM HH:mm\"" },
    { id: "appearance.top-bar.clock.iso",                parent: "appearance.top-bar.clock", kind: "action", label: "2026-05-03 14:30",      symbol: "schedule", when: "[[ $(omarchy-bar position) != \"left\" && $(omarchy-bar position) != \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock format) == \"yyyy-MM-dd HH:mm\" ]]",     action: "omarchy-bar set omarchy.clock format \"yyyy-MM-dd HH:mm\"" },
    { id: "appearance.top-bar.clock.stacked-24h",        parent: "appearance.top-bar.clock", kind: "action", label: "14 — 30",               symbol: "schedule", when: "[[ $(omarchy-bar position) == \"left\" || $(omarchy-bar position) == \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock verticalFormat) == $'HH\\n—\\nmm' ]]",  action: "omarchy-bar set omarchy.clock verticalFormat $'HH\\n—\\nmm'" },
    { id: "appearance.top-bar.clock.stacked-time",       parent: "appearance.top-bar.clock", kind: "action", label: "14 30",                 symbol: "schedule", when: "[[ $(omarchy-bar position) == \"left\" || $(omarchy-bar position) == \"right\" ]]", checked: "[[ $(omarchy-bar get omarchy.clock verticalFormat) == $'HH\\nmm' ]]",       action: "omarchy-bar set omarchy.clock verticalFormat $'HH\\nmm'" },

    {
      id: "appearance.windows", parent: "appearance", kind: "menu",
      label: "Windows", symbol: "web_asset", aliases: ["gaps", "corners", "opacity"]
    },
    { id: "appearance.windows.gaps-on",     parent: "appearance.windows", kind: "action", label: "Window Gaps On",     symbol: "dashboard", when: "omarchy-hyprland-toggle-enabled window-no-gaps",   action: "omarchy-hyprland-window-gaps-toggle" },
    { id: "appearance.windows.gaps-off",    parent: "appearance.windows", kind: "action", label: "Window Gaps Off",    symbol: "dashboard", when: "! omarchy-hyprland-toggle-enabled window-no-gaps", action: "omarchy-hyprland-window-gaps-toggle" },
    { id: "appearance.windows.corners",     parent: "appearance.windows", kind: "menu",   label: "Window Corners",     symbol: "rounded_corner" },
    { id: "appearance.windows.corners.theme",   parent: "appearance.windows.corners", kind: "action", label: "Theme Corners",   symbol: "rounded_corner", checked: "[[ $(omarchy-hyprland-corners) == \"theme\" ]]",   action: "omarchy-hyprland-corners theme" },
    { id: "appearance.windows.corners.rounded", parent: "appearance.windows.corners", kind: "action", label: "Rounded Corners", symbol: "rounded_corner", checked: "[[ $(omarchy-hyprland-corners) == \"rounded\" ]]", action: "omarchy-hyprland-corners rounded" },
    { id: "appearance.windows.corners.sharp",   parent: "appearance.windows.corners", kind: "action", label: "Sharp Corners",   symbol: "rounded_corner", checked: "[[ $(omarchy-hyprland-corners) == \"sharp\" ]]",   action: "omarchy-hyprland-corners sharp" },
    { id: "appearance.windows.opacity",     parent: "appearance.windows", kind: "menu",   label: "Window Opacity",     symbol: "blur_on" },
    { id: "appearance.windows.opacity.opaque",      parent: "appearance.windows.opacity", kind: "action", label: "Opaque",      symbol: "blur_on", checked: "[[ $(omarchy-hyprland-window-transparency) == \"opaque\" ]]",      action: "omarchy-hyprland-window-transparency opaque" },
    { id: "appearance.windows.opacity.glassy",      parent: "appearance.windows.opacity", kind: "action", label: "Glassy",      symbol: "blur_on", checked: "[[ $(omarchy-hyprland-window-transparency) == \"glassy\" ]]",      action: "omarchy-hyprland-window-transparency glassy" },
    { id: "appearance.windows.opacity.transparent", parent: "appearance.windows.opacity", kind: "action", label: "Transparent", symbol: "blur_on", checked: "[[ $(omarchy-hyprland-window-transparency) == \"transparent\" ]]", action: "omarchy-hyprland-window-transparency transparent" },
    { id: "appearance.windows.ratio-on",    parent: "appearance.windows", kind: "action", label: "1-Window Ratio On",  symbol: "web_asset", when: "! omarchy-hyprland-toggle-enabled single-window-aspect-ratio", action: "omarchy-hyprland-window-single-square-aspect-toggle" },
    { id: "appearance.windows.ratio-off",   parent: "appearance.windows", kind: "action", label: "1-Window Ratio Off", symbol: "web_asset", when: "omarchy-hyprland-toggle-enabled single-window-aspect-ratio",   action: "omarchy-hyprland-window-single-square-aspect-toggle" },

    {
      id: "appearance.workspace-layout", parent: "appearance", kind: "menu",
      label: "Workspace Layout", symbol: "dashboard", aliases: ["tiling", "floating", "layout"]
    },
    { id: "appearance.workspace-layout.dwindle",   parent: "appearance.workspace-layout", kind: "action", label: "Tiling",    symbol: "dashboard", checked: "[[ $(omarchy-hyprland-workspace-layout-default) == \"dwindle\" ]]",   action: "omarchy-hyprland-workspace-layout-default dwindle" },
    { id: "appearance.workspace-layout.scrolling", parent: "appearance.workspace-layout", kind: "action", label: "Scrolling", symbol: "dashboard", checked: "[[ $(omarchy-hyprland-workspace-layout-default) == \"scrolling\" ]]", action: "omarchy-hyprland-workspace-layout-default scrolling" },
    { id: "appearance.workspace-layout.floating",  parent: "appearance.workspace-layout", kind: "action", label: "Floating",  symbol: "dashboard", checked: "[[ $(omarchy-hyprland-workspace-layout-default) == \"floating\" ]]",  action: "omarchy-hyprland-workspace-layout-default floating" },

    {
      id: "appearance.animations-on", parent: "appearance", kind: "action",
      label: "Animations On", symbol: "animation",
      when: "omarchy-hyprland-toggle-enabled no-animations",
      action: "omarchy-toggle-animations"
    },
    {
      id: "appearance.animations-off", parent: "appearance", kind: "action",
      label: "Animations Off", symbol: "animation",
      when: "! omarchy-hyprland-toggle-enabled no-animations",
      action: "omarchy-toggle-animations"
    },
    {
      id: "appearance.font", parent: "appearance", kind: "menu",
      label: "Font", symbol: "text_fields", provider: "fonts"
    },

    // ---- Tools (1-click daily utilities & toggles) ----
    {
      id: "tools.screenshot", parent: "tools", kind: "action",
      label: "Screenshot", symbol: "screenshot_region", aliases: ["capture", "snap"],
      action: "omarchy-capture-screenshot"
    },
    {
      id: "tools.screenrecord", parent: "tools", kind: "menu",
      label: "Screenrecord", symbol: "videocam", aliases: ["record", "screenrecording"]
    },
    { id: "tools.screenrecord.stop",          parent: "tools.screenrecord", kind: "action", label: "Stop Screenrecording",           symbol: "videocam", when: "omarchy-capture-screenrecording --status", action: "omarchy-capture-screenrecording --stop-recording" },
    { id: "tools.screenrecord.no-audio",      parent: "tools.screenrecord", kind: "action", label: "Record (No Audio)",              symbol: "videocam", action: "omarchy-capture-screenrecording" },
    { id: "tools.screenrecord.desktop-audio", parent: "tools.screenrecord", kind: "action", label: "Record + Desktop Audio",         symbol: "videocam", action: "omarchy-capture-screenrecording --with-desktop-audio" },
    { id: "tools.screenrecord.microphone",    parent: "tools.screenrecord", kind: "action", label: "Record + Desktop & Mic",         symbol: "videocam", action: "omarchy-capture-screenrecording --with-desktop-audio --with-microphone-audio" },
    { id: "tools.screenrecord.webcam",        parent: "tools.screenrecord", kind: "action", label: "Record + Audio & Webcam",        symbol: "videocam", when: "omarchy-hw-webcam", action: "omarchy-capture-screenrecording-with-webcam" },

    {
      id: "tools.color", parent: "tools", kind: "action",
      label: "Color Picker", symbol: "colorize", aliases: ["hyprpicker", "eyedropper"],
      action: "pkill hyprpicker || hyprpicker -a"
    },
    {
      id: "tools.ocr", parent: "tools", kind: "action",
      label: "Extract Text (OCR)", symbol: "text_fields", aliases: ["ocr", "text"],
      action: "omarchy-capture-text"
    },
    {
      id: "tools.qr", parent: "tools", kind: "action",
      label: "Scan QR Code", symbol: "qr_code_2", aliases: ["qr"],
      action: "omarchy-capture-qr"
    },
    {
      id: "tools.clipboard", parent: "tools", kind: "action",
      label: "Clipboard History", symbol: "content_paste", aliases: ["clipboard", "paste"],
      action: "omarchy-shell shell toggle omarchy.clipboard"
    },
    {
      id: "tools.emoji", parent: "tools", kind: "action",
      label: "Emoji Picker", symbol: "sentiment_satisfied", aliases: ["emoji", "emojis"],
      action: "omarchy-menu-emoji"
    },
    {
      id: "tools.nightlight-on", parent: "tools", kind: "action",
      label: "Night Light On", symbol: "dark_mode", aliases: ["nightlight", "blue light"],
      when: "[[ $(omarchy-toggle-nightlight --status) != *'\"enabled\":true'* ]]",
      action: "omarchy-toggle-nightlight"
    },
    {
      id: "tools.nightlight-off", parent: "tools", kind: "action",
      label: "Night Light Off", symbol: "light_mode", aliases: ["nightlight", "blue light"],
      when: "[[ $(omarchy-toggle-nightlight --status) == *'\"enabled\":true'* ]]",
      action: "omarchy-toggle-nightlight"
    },
    {
      id: "tools.dnd-off", parent: "tools", kind: "action",
      label: "Notifications On", symbol: "notifications_off", aliases: ["dnd", "do not disturb"],
      when: "[[ $(omarchy-shell notifications isDnd) == on ]]",
      action: "omarchy-toggle-notification-silencing"
    },
    {
      id: "tools.dnd-on", parent: "tools", kind: "action",
      label: "Silence Notifications", symbol: "notifications_off", aliases: ["dnd", "do not disturb"],
      when: "[[ $(omarchy-shell notifications isDnd) != on ]]",
      action: "omarchy-toggle-notification-silencing"
    },
    {
      id: "tools.awake-on", parent: "tools", kind: "action",
      label: "Stay Awake", symbol: "coffee", aliases: ["caffeine", "idle"],
      when: "[[ ! -f ~/.local/state/omarchy/indicators/stay-awake ]]",
      action: "omarchy-toggle-idle"
    },
    {
      id: "tools.awake-off", parent: "tools", kind: "action",
      label: "Allow Sleep", symbol: "bedtime", aliases: ["caffeine", "idle"],
      when: "[[ -f ~/.local/state/omarchy/indicators/stay-awake ]]",
      action: "omarchy-toggle-idle"
    },
    {
      id: "tools.reminder", parent: "tools", kind: "menu",
      label: "Reminders", symbol: "alarm", aliases: ["remind", "timer"]
    },
    { id: "tools.reminder.set",   parent: "tools.reminder", kind: "action", label: "Set Reminder", symbol: "alarm", action: "omarchy-reminder -i" },
    { id: "tools.reminder.show",  parent: "tools.reminder", kind: "action", label: "Show All",     symbol: "alarm", action: "omarchy-reminder show" },
    { id: "tools.reminder.clear", parent: "tools.reminder", kind: "action", label: "Clear All",    symbol: "alarm", action: "omarchy-reminder clear" },

    {
      id: "tools.share", parent: "tools", kind: "menu",
      label: "Share", symbol: "share", aliases: ["localsend", "send"]
    },
    { id: "tools.share.clipboard", parent: "tools.share", kind: "action", label: "Share Clipboard",    symbol: "content_paste", action: "omarchy-menu-share clipboard" },
    { id: "tools.share.file",      parent: "tools.share", kind: "action", label: "Share File",         symbol: "description",   action: "omarchy-menu-share file" },
    { id: "tools.share.folder",    parent: "tools.share", kind: "action", label: "Share Folder",       symbol: "folder",        action: "omarchy-menu-share folder" },
    { id: "tools.share.receive",   parent: "tools.share", kind: "action", label: "Receive (LocalSend)", symbol: "download",     action: "uwsm-app -- localsend" },

    {
      id: "tools.transcode", parent: "tools", kind: "action",
      label: "Transcode Video", symbol: "movie_edit", aliases: ["convert", "ffmpeg"],
      action: "omarchy-transcode"
    },

    // Direct-hotkey virtual groups (not shown in Tools list, only opened via Super+Ctrl+C / Super+Ctrl+O).
    { id: "capture_group", parent: "_hidden", kind: "menu", label: "Capture", symbol: "screenshot_region" },
    { id: "capture_group.screenshot",   parent: "capture_group", kind: "action", label: "Screenshot",         symbol: "screenshot_region", action: "omarchy-capture-screenshot" },
    { id: "capture_group.screenrecord", parent: "capture_group", kind: "link",   label: "Screenrecord",       symbol: "videocam",          target: "tools.screenrecord" },
    { id: "capture_group.ocr",          parent: "capture_group", kind: "action", label: "Extract Text (OCR)", symbol: "text_fields",       action: "omarchy-capture-text" },
    { id: "capture_group.qr",           parent: "capture_group", kind: "action", label: "Scan QR Code",       symbol: "qr_code_2",         action: "omarchy-capture-qr" },
    { id: "capture_group.color",        parent: "capture_group", kind: "action", label: "Color Picker",       symbol: "colorize",          action: "pkill hyprpicker || hyprpicker -a" },

    { id: "toggle_group", parent: "_hidden", kind: "menu", label: "Quick Toggles", symbol: "tune" },
    { id: "toggle_group.nightlight-on",  parent: "toggle_group", kind: "action", label: "Night Light On",        symbol: "dark_mode",         when: "[[ $(omarchy-toggle-nightlight --status) != *'\"enabled\":true'* ]]", action: "omarchy-toggle-nightlight" },
    { id: "toggle_group.nightlight-off", parent: "toggle_group", kind: "action", label: "Night Light Off",       symbol: "light_mode",        when: "[[ $(omarchy-toggle-nightlight --status) == *'\"enabled\":true'* ]]", action: "omarchy-toggle-nightlight" },
    { id: "toggle_group.dnd-off",        parent: "toggle_group", kind: "action", label: "Notifications On",      symbol: "notifications_off", when: "[[ $(omarchy-shell notifications isDnd) == on ]]", action: "omarchy-toggle-notification-silencing" },
    { id: "toggle_group.dnd-on",         parent: "toggle_group", kind: "action", label: "Silence Notifications", symbol: "notifications_off", when: "[[ $(omarchy-shell notifications isDnd) != on ]]", action: "omarchy-toggle-notification-silencing" },
    { id: "toggle_group.awake-on",       parent: "toggle_group", kind: "action", label: "Stay Awake",            symbol: "coffee",            when: "[[ ! -f ~/.local/state/omarchy/indicators/stay-awake ]]", action: "omarchy-toggle-idle" },
    { id: "toggle_group.awake-off",      parent: "toggle_group", kind: "action", label: "Allow Sleep",           symbol: "bedtime",           when: "[[ -f ~/.local/state/omarchy/indicators/stay-awake ]]", action: "omarchy-toggle-idle" },

    // ---- Settings (Real OS & Desktop Settings — properly categorized!) ----
    {
      id: "settings.keybindings", parent: "settings", kind: "action",
      label: "Keybindings", symbol: "keyboard", aliases: ["shortcuts", "hotkeys", "keys"],
      action: "[[ -d \"$HOME/.config/omarchy/plugins/io.github.mivor7.keybindings\" ]] && omarchy-shell shell summon io.github.mivor7.keybindings || omarchy-launch-config-editor \"$HOME/.config/hypr/bindings.lua\""
    },
    {
      id: "settings.datetime", parent: "settings", kind: "menu",
      label: "Date & Time", symbol: "schedule", aliases: ["time", "timezone", "clock", "ntp"]
    },
    {
      id: "settings.datetime.timezone", parent: "settings.datetime", kind: "action",
      label: "Timezone", symbol: "public", aliases: ["tz", "region"],
      action: "tz=$(timedatectl list-timezones | omarchy-menu-select 'Timezone' -- --width 520 --maxheight 520) && [[ -n $tz ]] && pkexec timedatectl set-timezone \"$tz\" && omarchy-shell -q omarchy.clock refresh && notify-send 'Timezone updated' \"$tz\""
    },
    {
      id: "settings.datetime.sync", parent: "settings.datetime", kind: "action",
      label: "Sync Time (NTP)", symbol: "schedule", aliases: ["ntp", "clock sync"],
      action: "omarchy-launch-floating-terminal-with-presentation omarchy-update-time"
    },

    {
      id: "settings.hardware", parent: "settings", kind: "menu",
      label: "Display & Hardware", symbol: "monitor", aliases: ["monitors", "touchpad", "gpu", "screen"]
    },
    { id: "settings.hardware.monitors",        parent: "settings.hardware", kind: "action", label: "Monitors Config",         symbol: "monitor",   action: "omarchy-launch-config-editor \"$HOME/.config/hypr/monitors.lua\"" },
    { id: "settings.hardware.laptop-on",       parent: "settings.hardware", kind: "action", label: "Laptop Display On",       symbol: "monitor",   when: "omarchy-hw-laptop && omarchy-hyprland-toggle-enabled internal-monitor-disable",   action: "omarchy-hyprland-monitor-internal toggle" },
    { id: "settings.hardware.laptop-off",      parent: "settings.hardware", kind: "action", label: "Laptop Display Off",      symbol: "monitor",   when: "omarchy-hw-laptop && ! omarchy-hyprland-toggle-enabled internal-monitor-disable", action: "omarchy-hyprland-monitor-internal toggle" },
    { id: "settings.hardware.mirror-on",       parent: "settings.hardware", kind: "action", label: "Display Mirroring On",    symbol: "monitor",   when: "omarchy-hw-laptop && ! omarchy-hyprland-toggle-enabled internal-monitor-mirror",  action: "omarchy-hyprland-monitor-internal-mirror toggle" },
    { id: "settings.hardware.mirror-off",      parent: "settings.hardware", kind: "action", label: "Display Mirroring Off",   symbol: "monitor",   when: "omarchy-hw-laptop && omarchy-hyprland-toggle-enabled internal-monitor-mirror",    action: "omarchy-hyprland-monitor-internal-mirror toggle" },
    { id: "settings.hardware.gpu-hybrid",      parent: "settings.hardware", kind: "action", label: "Switch to Hybrid GPU",    symbol: "memory",    when: "omarchy-hw-hybrid-gpu && ! grep -q '\"mode\": \"Hybrid\"' /etc/supergfxd.conf",   action: "omarchy-launch-floating-terminal-with-presentation omarchy-toggle-hybrid-gpu" },
    { id: "settings.hardware.gpu-integrated",  parent: "settings.hardware", kind: "action", label: "Switch to Integrated GPU",symbol: "memory",    when: "omarchy-hw-hybrid-gpu && grep -q '\"mode\": \"Hybrid\"' /etc/supergfxd.conf",     action: "omarchy-launch-floating-terminal-with-presentation omarchy-toggle-hybrid-gpu" },
    { id: "settings.hardware.touchpad-on",     parent: "settings.hardware", kind: "action", label: "Enable Touchpad",         symbol: "touch_app", when: "omarchy-hw-touchpad && [[ -f ~/.local/state/omarchy/toggles/hypr/touchpad-disabled-name ]]",   action: "omarchy-toggle-touchpad" },
    { id: "settings.hardware.touchpad-off",    parent: "settings.hardware", kind: "action", label: "Disable Touchpad",        symbol: "touch_app", when: "omarchy-hw-touchpad && [[ ! -f ~/.local/state/omarchy/toggles/hypr/touchpad-disabled-name ]]", action: "omarchy-toggle-touchpad" },
    { id: "settings.hardware.touchscreen-on",  parent: "settings.hardware", kind: "action", label: "Enable Touchscreen",      symbol: "touch_app", when: "omarchy-hw-touchscreen && [[ -f ~/.local/state/omarchy/toggles/hypr/touchscreen-disabled-name ]]",   action: "omarchy-toggle-touchscreen" },
    { id: "settings.hardware.touchscreen-off", parent: "settings.hardware", kind: "action", label: "Disable Touchscreen",     symbol: "touch_app", when: "omarchy-hw-touchscreen && [[ ! -f ~/.local/state/omarchy/toggles/hypr/touchscreen-disabled-name ]]", action: "omarchy-toggle-touchscreen" },

    {
      id: "settings.input", parent: "settings", kind: "menu",
      label: "Input & Language", symbol: "translate", aliases: ["keyboard", "language", "typing", "fcitx"]
    },
    { id: "settings.input.keyboard", parent: "settings.input", kind: "action", label: "Keyboard Layouts", symbol: "keyboard",  action: "omarchy-setup-keyboard" },
    { id: "settings.input.ime",      parent: "settings.input", kind: "action", label: "Input Methods",    symbol: "keyboard",  action: "omarchy-setup-input" },
    { id: "settings.input.config",   parent: "settings.input", kind: "action", label: "Input Config",     symbol: "touch_app", when: "[[ -f ~/.config/hypr/input.lua ]]", action: "omarchy-launch-config-editor \"$HOME/.config/hypr/input.lua\"" },
    { id: "settings.input.language", parent: "settings.input", kind: "menu",   label: "System Language",  symbol: "translate", provider: "languages" },

    {
      id: "settings.defaults", parent: "settings", kind: "menu",
      label: "Default Apps", symbol: "star", aliases: ["default", "browser", "terminal", "editor"]
    },
    { id: "settings.defaults.browser",  parent: "settings.defaults", kind: "menu", label: "Browser",   symbol: "public" },
    { id: "settings.defaults.browser.chrome",       parent: "settings.defaults.browser", kind: "action", label: "Google Chrome", symbol: "public", when: "omarchy-cmd-present google-chrome-stable", checked: "[[ \"$(omarchy-default-browser)\" == \"chrome\" ]]",       action: "omarchy-default-browser chrome" },
    { id: "settings.defaults.browser.firefox",      parent: "settings.defaults.browser", kind: "action", label: "Firefox",       symbol: "public", when: "omarchy-cmd-present firefox",              checked: "[[ \"$(omarchy-default-browser)\" == \"firefox\" ]]",      action: "omarchy-default-browser firefox" },
    { id: "settings.defaults.browser.brave",        parent: "settings.defaults.browser", kind: "action", label: "Brave",         symbol: "public", when: "omarchy-cmd-present brave",                checked: "[[ \"$(omarchy-default-browser)\" == \"brave\" ]]",        action: "omarchy-default-browser brave" },
    { id: "settings.defaults.browser.zen",          parent: "settings.defaults.browser", kind: "action", label: "Zen Browser",   symbol: "public", when: "omarchy-cmd-present zen-browser",          checked: "[[ \"$(omarchy-default-browser)\" == \"zen\" ]]",          action: "omarchy-default-browser zen" },
    { id: "settings.defaults.browser.edge",         parent: "settings.defaults.browser", kind: "action", label: "Edge",          symbol: "public", when: "omarchy-cmd-present microsoft-edge-stable",checked: "[[ \"$(omarchy-default-browser)\" == \"edge\" ]]",         action: "omarchy-default-browser edge" },

    { id: "settings.defaults.terminal", parent: "settings.defaults", kind: "menu", label: "Terminal",  symbol: "terminal" },
    { id: "settings.defaults.terminal.kitty",     parent: "settings.defaults.terminal", kind: "action", label: "Kitty",     symbol: "terminal", when: "omarchy-cmd-present kitty",     checked: "[[ \"$(omarchy-default-terminal)\" == \"kitty\" ]]",     action: "omarchy-default-terminal kitty" },
    { id: "settings.defaults.terminal.foot",      parent: "settings.defaults.terminal", kind: "action", label: "Foot",      symbol: "terminal", when: "omarchy-cmd-present foot",      checked: "[[ \"$(omarchy-default-terminal)\" == \"foot\" ]]",      action: "omarchy-default-terminal foot" },
    { id: "settings.defaults.terminal.ghostty",   parent: "settings.defaults.terminal", kind: "action", label: "Ghostty",   symbol: "terminal", when: "omarchy-cmd-present ghostty",   checked: "[[ \"$(omarchy-default-terminal)\" == \"ghostty\" ]]",   action: "omarchy-default-terminal ghostty" },
    { id: "settings.defaults.terminal.alacritty", parent: "settings.defaults.terminal", kind: "action", label: "Alacritty", symbol: "terminal", when: "omarchy-cmd-present alacritty", checked: "[[ \"$(omarchy-default-terminal)\" == \"alacritty\" ]]", action: "omarchy-default-terminal alacritty" },

    { id: "settings.defaults.editor",   parent: "settings.defaults", kind: "menu", label: "Editor",    symbol: "edit_note" },
    { id: "settings.defaults.editor.vscode",  parent: "settings.defaults.editor", kind: "action", label: "VS Code",      symbol: "edit_note", when: "omarchy-cmd-present code",    checked: "[[ \"$(omarchy-default-editor)\" == \"code\" ]]",         action: "omarchy-default-editor code" },
    { id: "settings.defaults.editor.neovim",  parent: "settings.defaults.editor", kind: "action", label: "Neovim",       symbol: "edit_note", when: "omarchy-cmd-present nvim",    checked: "[[ \"$(omarchy-default-editor)\" == \"nvim\" ]]",         action: "omarchy-default-editor nvim" },
    { id: "settings.defaults.editor.zed",     parent: "settings.defaults.editor", kind: "action", label: "Zed",          symbol: "edit_note", when: "omarchy-cmd-present zeditor", checked: "[[ \"$(omarchy-default-editor)\" == \"zed\" ]]",          action: "omarchy-default-editor zed" },
    { id: "settings.defaults.editor.helix",   parent: "settings.defaults.editor", kind: "action", label: "Helix",        symbol: "edit_note", when: "omarchy-cmd-present helix",   checked: "[[ \"$(omarchy-default-editor)\" == \"helix\" ]]",        action: "omarchy-default-editor helix" },
    { id: "settings.defaults.editor.vim",     parent: "settings.defaults.editor", kind: "action", label: "Vim",          symbol: "edit_note", when: "omarchy-cmd-present vim",     checked: "[[ \"$(omarchy-default-editor)\" == \"vim\" ]]",          action: "omarchy-default-editor vim" },
    { id: "settings.defaults.editor.emacs",   parent: "settings.defaults.editor", kind: "action", label: "Emacs",        symbol: "edit_note", when: "omarchy-cmd-present emacs",   checked: "[[ \"$(omarchy-default-editor)\" == \"emacs\" ]]",        action: "omarchy-default-editor emacs" },

    { id: "settings.defaults.dictation", parent: "settings.defaults", kind: "menu", label: "Dictation", symbol: "volume_up" },
    { id: "settings.defaults.dictation.superwhisper", parent: "settings.defaults.dictation", kind: "action", label: "Superwhisper", symbol: "volume_up", when: "omarchy-cmd-present superwhisper", checked: "[[ \"$(omarchy-default-dictation)\" == \"superwhisper\" ]]", action: "omarchy-default-dictation superwhisper" },
    { id: "settings.defaults.dictation.voxtype",      parent: "settings.defaults.dictation", kind: "action", label: "Voxtype",      symbol: "volume_up", when: "omarchy-cmd-present voxtype",      checked: "[[ \"$(omarchy-default-dictation)\" == \"voxtype\" ]]",      action: "omarchy-default-dictation voxtype" },

    {
      id: "settings.network", parent: "settings", kind: "menu",
      label: "Network", symbol: "lan", aliases: ["wifi", "dns", "internet", "speedtest"]
    },
    { id: "settings.network.dns",            parent: "settings.network",     kind: "menu",   label: "DNS",                symbol: "dns" },
    { id: "settings.network.dns.dhcp",       parent: "settings.network.dns", kind: "action", label: "Automatic (DHCP)",   symbol: "dns", checked: "[[ \"$(omarchy-dns)\" == \"DHCP\" ]]",       action: "omarchy-dns DHCP" },
    { id: "settings.network.dns.cloudflare", parent: "settings.network.dns", kind: "action", label: "Cloudflare (1.1.1.1)",symbol: "dns", checked: "[[ \"$(omarchy-dns)\" == \"Cloudflare\" ]]", action: "omarchy-dns Cloudflare" },
    { id: "settings.network.dns.google",     parent: "settings.network.dns", kind: "action", label: "Google (8.8.8.8)",   symbol: "dns", checked: "[[ \"$(omarchy-dns)\" == \"Google\" ]]",     action: "omarchy-dns Google" },
    { id: "settings.network.dns.custom",     parent: "settings.network.dns", kind: "action", label: "Custom DNS",         symbol: "dns", checked: "[[ \"$(omarchy-dns)\" == \"Custom\" ]]",     action: "omarchy-launch-floating-terminal-with-presentation 'omarchy-dns Custom'" },
    { id: "settings.network.qr",             parent: "settings.network",     kind: "action", label: "Wi-Fi QR Code",      symbol: "qr_code_2", when: "omarchy-network-wifi-connected", action: "omarchy-shell shell summon omarchy.wifiqr" },
    { id: "settings.network.speedtest",      parent: "settings.network",     kind: "action", label: "Network Speed Test", symbol: "speed",     action: "omarchy-shell shell summon omarchy.speedtest" },

    {
      id: "settings.security", parent: "settings", kind: "menu",
      label: "Security & Passwords", symbol: "shield", aliases: ["password", "passwd", "fingerprint", "ssh", "sudo", "encryption"]
    },
    { id: "settings.security.user-password",     parent: "settings.security", kind: "action", label: "Change User Password",  symbol: "password",    action: "omarchy-launch-floating-terminal-with-presentation passwd" },
    { id: "settings.security.drive-password",    parent: "settings.security", kind: "action", label: "Drive Encryption Key",  symbol: "hard_drive",  action: "omarchy-launch-floating-terminal-with-presentation omarchy-drive-password" },
    { id: "settings.security.fingerprint",       parent: "settings.security", kind: "action", label: "Fingerprint",           symbol: "fingerprint", when: "omarchy-hw-fingerprint", action: "omarchy-launch-floating-terminal-with-presentation omarchy-setup-security-fingerprint" },
    { id: "settings.security.fido2",             parent: "settings.security", kind: "action", label: "FIDO2 Security Key",    symbol: "key",         action: "omarchy-launch-floating-terminal-with-presentation omarchy-setup-security-fido2" },
    { id: "settings.security.sshd",              parent: "settings.security", kind: "action", label: "SSH Server (SSHD)",     symbol: "terminal",    action: "omarchy-launch-floating-terminal-with-presentation omarchy-setup-security-sshd" },
    { id: "settings.security.ssh-agent",         parent: "settings.security", kind: "action", label: "SSH Agent",             symbol: "key",         when: "! systemctl --user -q is-enabled gcr-ssh-agent.socket", action: "omarchy-launch-floating-terminal-with-presentation omarchy-setup-security-ssh-agent" },
    { id: "settings.security.passwordless-sudo", parent: "settings.security", kind: "action", label: "Passwordless Sudo",     symbol: "shield",      action: "omarchy-launch-floating-terminal-with-presentation omarchy-sudo-passwordless" },

    {
      id: "settings.configs", parent: "settings", kind: "menu",
      label: "Config Files", symbol: "edit_note", aliases: ["hyprland", "hyprsunset", "dotfiles"]
    },
    { id: "settings.configs.hyprland",   parent: "settings.configs", kind: "action", label: "Hyprland Config",   symbol: "edit_note", action: "omarchy-launch-config-editor \"$HOME/.config/hypr/hyprland.lua\"" },
    { id: "settings.configs.hyprsunset", parent: "settings.configs", kind: "action", label: "Hyprsunset Config", symbol: "dark_mode", action: "omarchy-launch-config-editor ~/.config/hypr/hyprsunset.conf && omarchy-restart-hyprsunset" },

    // ---- System (Updates, Maintenance, Service Restarts, Info) ----
    {
      id: "system_ops.update", parent: "system_ops", kind: "action",
      label: "Update System", symbol: "sync", aliases: ["upgrade", "pacman", "system update"],
      action: "omarchy-launch-floating-terminal-with-presentation omarchy-update"
    },
    {
      id: "system_ops.restart", parent: "system_ops", kind: "menu",
      label: "Restart Service", symbol: "restart_alt", aliases: ["reload", "audio", "wifi", "bluetooth", "shell", "trackpad"]
    },
    { id: "system_ops.restart.shell",      parent: "system_ops.restart", kind: "action", label: "Desktop Shell", symbol: "layers",    action: "omarchy-restart-shell" },
    { id: "system_ops.restart.hyprsunset", parent: "system_ops.restart", kind: "action", label: "Night Light",   symbol: "dark_mode", action: "omarchy-restart-hyprsunset" },
    { id: "system_ops.restart.audio",      parent: "system_ops.restart", kind: "action", label: "Audio",         symbol: "volume_up", action: "omarchy-launch-floating-terminal-with-presentation omarchy-restart-audio" },
    { id: "system_ops.restart.wifi",       parent: "system_ops.restart", kind: "action", label: "Wi-Fi",         symbol: "wifi",      action: "omarchy-launch-floating-terminal-with-presentation omarchy-restart-wifi" },
    { id: "system_ops.restart.bluetooth",  parent: "system_ops.restart", kind: "action", label: "Bluetooth",     symbol: "bluetooth", action: "omarchy-launch-floating-terminal-with-presentation omarchy-restart-bluetooth" },
    { id: "system_ops.restart.trackpad",   parent: "system_ops.restart", kind: "action", label: "Trackpad",      symbol: "touch_app", action: "omarchy-launch-floating-terminal-with-presentation omarchy-restart-trackpad" },

    {
      id: "system_ops.kernel", parent: "system_ops", kind: "menu",
      label: "Kernel", symbol: "developer_board",
      when: "(( $(omarchy-kernel list | wc -l) > 1 ))",
      provider: "kernels"
    },
    {
      id: "system_ops.firmware", parent: "system_ops", kind: "action",
      label: "Firmware Update", symbol: "memory", aliases: ["fwupd", "bios"],
      action: "omarchy-launch-floating-terminal-with-presentation omarchy-update-firmware"
    },
    {
      id: "system_ops.disk-speedtest", parent: "system_ops", kind: "action",
      label: "Disk Speed Test", symbol: "hard_drive", aliases: ["benchmark", "ssd"],
      action: "omarchy-shell shell summon omarchy.disk-speedtest"
    },
    {
      id: "system_ops.crash-on", parent: "system_ops", kind: "action",
      label: "Crash Capture On", symbol: "bug_report",
      when: "omarchy-toggle-enabled crash-capture-off",
      action: "omarchy-toggle-crash-capture"
    },
    {
      id: "system_ops.crash-off", parent: "system_ops", kind: "action",
      label: "Crash Capture Off", symbol: "bug_report",
      when: "! omarchy-toggle-enabled crash-capture-off",
      action: "omarchy-toggle-crash-capture"
    },
    {
      id: "system_ops.about", parent: "system_ops", kind: "action",
      label: "About System", symbol: "info", aliases: ["info", "specs", "fastfetch"],
      action: "omarchy-launch-about"
    },

    // ---- Power (Always 1-click in footer bar + dedicated Super+Escape quick menu) ----
    {
      id: "power.lock", parent: "power", kind: "action",
      label: "Lock", symbol: "lock", aliases: ["lock screen"],
      action: "omarchy-system-lock"
    },
    {
      id: "power.suspend", parent: "power", kind: "action",
      label: "Suspend", symbol: "bedtime", aliases: ["sleep"],
      when: "! omarchy-toggle-enabled suspend-off && ! omarchy-sleep-disabled",
      action: "systemctl suspend"
    },
    {
      id: "power.hibernate", parent: "power", kind: "action",
      label: "Hibernate", symbol: "ac_unit",
      when: "omarchy-hibernation-available && ! omarchy-sleep-disabled",
      action: "systemctl hibernate"
    },
    {
      id: "power.logout", parent: "power", kind: "action",
      label: "Logout", symbol: "logout", aliases: ["sign out", "exit"],
      action: "omarchy-system logout"
    },
    {
      id: "power.reboot", parent: "power", kind: "action",
      label: "Reboot", symbol: "restart_alt", aliases: ["restart"],
      action: "omarchy-system reboot"
    },
    {
      id: "power.shutdown", parent: "power", kind: "action",
      label: "Shutdown", symbol: "power_settings_new", aliases: ["power off", "turn off"],
      action: "omarchy-system shutdown"
    }
  ]

  var items = {}
  var order = []
  items["root"] = { id: "root", parent: "", kind: "menu", label: "Menu", symbol: "", aliases: [], searchTerms: [], when: "", checked: "", disabled: "", action: "", provider: "", target: "", order: 0 }
  order.push("root")

  for (var i = 0; i < list.length; i++) {
    var src = list[i]
    var entry = {
      id: src.id,
      parent: src.parent || "root",
      kind: src.kind || (src.action ? "action" : (src.target ? "link" : "menu")),
      label: src.label || src.id,
      title: src.title || "",
      symbol: src.symbol || "",
      icon: "",
      iconFont: "",
      target: src.target || "",
      description: src.description || "",
      action: src.action || "",
      provider: src.provider || "",
      aliases: src.aliases || [],
      searchTerms: src.searchTerms || [],
      when: src.when || "",
      checked: src.checked || "",
      disabled: src.disabled || "",
      order: order.length
    }
    items[entry.id] = entry
    order.push(entry.id)
  }

  return { items: items, itemOrder: order }
}

function resolveRoute(input) {
  var key = String(input || "").toLowerCase().trim()
  if (ROUTE_MAP[key]) {
    var r = ROUTE_MAP[key]
    return { mode: r.mode, section: r.section, stack: r.stack.slice() }
  }
  return { mode: "launcher", section: "apps", stack: ["apps"] }
}
