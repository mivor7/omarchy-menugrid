# Arch menu

A two-pane application and system menu for the Omarchy shell. Apps sit on the right, Appearance, Tools, Settings, and System sit on the left, and power actions stay on the bottom bar. Super+Escape opens a compact power dialog.

![Arch menu](preview.png)

![Power](screenshots/power.png)

## Install

```sh
omarchy plugin add https://github.com/mivor7/omarchy-menugrid.git --enable
```

## Remove

```sh
omarchy plugin remove io.github.mivor7.menugrid
```

Removal deletes the installed plugin directory. It does not change Hyprland bindings or the bar layout, other than dropping this overlay.

## Usage

Open the menu:

```sh
omarchy-shell shell summon io.github.mivor7.menugrid '{"menu":"root"}'
```

Open the power dialog:

```sh
omarchy-shell shell summon io.github.mivor7.menugrid '{"menu":"power"}'
```

Bind either command to a key if you want a permanent shortcut. The plugin does not add one on install.

The Settings entry named Keybindings opens [io.github.mivor7.keybindings](https://github.com/mivor7/omarchy-keybindings) when that plugin is installed. Otherwise it opens `~/.config/hypr/bindings.lua`.

Choosing an item runs the matching Omarchy command. Nothing runs until you choose it. Reset-to-stock commands are refused.

## Dependencies

- Omarchy shell (Quickshell)
- Python 3, from the standard library only, for theme app icons
- Optional: [io.github.mivor7.keybindings](https://github.com/mivor7/omarchy-keybindings)

`MenuModel.js` is adapted from the Omarchy shell menu plugin, which is MIT licensed. The launcher UI, catalog, icons, and icon resolver are original.

## License

MIT. See [LICENSE](LICENSE).
