# Halo

A radial quick launcher for macOS, in the spirit of Arc (the pie-menu launcher). A menu-bar app: press a hotkey and a wheel of shortcuts opens around the pointer.

## Use

- **Hold, point, release.** Hold the hotkey, move the pointer toward a slice, then let go to run it.
- **Tap.** Tap the hotkey and the wheel stays open. Then click a slice, press `1`–`9`, or use the arrow keys and Return.
- `Tab` / `Shift+Tab` switch menus. `Esc` (or clicking the centre) backs out of a group, then closes the wheel.
- Menu bar icon: open any menu, or **Settings** (⌘,). Opening Halo again from Finder or Spotlight also shows Settings.

## Settings

| Screen | What's there |
|---|---|
| General | launch at login, the terminal to use, clipboard history size, where the config file is |
| Appearance | illustrated themes (Sakura, Haunted, Pixel, Toon, Galaxy, Deep Sea) and plain ones, each in light and dark, background (glass, clear or solid), highlight and tint colours, halo and icon size, labels, with a live preview |
| Menus | add, reorder and delete menus, record a hotkey, and edit each slice. Drag a slice by its handle, or right-click it for Move Up and Move Down |

Changes apply at once and are saved for you.

## Install

```sh
./scripts/install.sh                                      # build, sign, copy to ~/Applications, launch
xcodebuild test -project Halo.xcodeproj -scheme Halo      # logic tests
```

Or open `Halo.xcodeproj` and press Run. The project signs with an "Apple Development" identity (override it with `HALO_SIGN_IDENTITY` in the script), so macOS keeps the Accessibility grant across rebuilds. Quit the installed Halo first when you run from Xcode, or the two compete for the same hotkeys.

```
Sources/Halo/            app, wheel, actions, config
Sources/Halo/Settings/   the settings screens
Sources/Halo/Art/        the illustrated themes, one file each
Resources/               AppIcon.icon (opens in Icon Composer), menu bar icon, Info.plist
Tests/HaloTests/         logic tests
```

Permissions are requested the first time a feature needs them:

| Feature | Permission |
|---|---|
| `paste`, `keys`, `window` | Accessibility |
| `screenshot` | Screen Recording |
| `applescript` that controls another app | Automation (per app) |

## Config file

You don't need to touch this. Settings are stored in `~/.config/halo/config.json`, and you can still edit it by hand. Halo picks up your edits the next time you press a hotkey or open Settings, and rewrites the formatting when you next change something there. If the JSON is invalid, Halo shows the error, keeps the last good config and never saves over the file.

```json
{
  "radius": 150,
  "terminal": "Ghostty",
  "historySize": 8,
  "theme": { "background": "solid", "mode": "system", "palette": "midnight", "iconSize": 30, "showLabels": true },
  "menus": [
    { "name": "Apps", "hotkey": "opt+space", "items": [ { "title": "Safari", "type": "app", "app": "Safari" } ] }
  ]
}
```

Hotkeys look like `opt+space`, `ctrl+opt+v` or `cmd+shift+1`. Modifiers are `cmd`, `opt`, `ctrl` and `shift`. Keys are letters, digits, punctuation, `space`, `return`, `tab`, `esc`, `delete`, the arrows and `f1`–`f12`. A menu doesn't need a hotkey; you can reach it with `Tab`.

`background` is `glass`, `clear` or `solid`; `mode` is `system`, `light` or `dark`; `palette` is `midnight`, `ember`, `forest`, `paper` or `mono`, each with light and dark colours; `accent` and `tint` (`#RRGGBB`) replace the palette's colours; `art` is `sakura`, `haunted`, `pixel`, `toon`, `galaxy` or `ocean`, or left out for a plain disc. Every theme field is optional.

Every item has a `title`, a `type` and an optional `icon` (an SF Symbol name). App items use the app's own icon by default.

| type | fields | does |
|---|---|---|
| `app` | `app` (name, bundle id or path) | open or focus an app |
| `apps` | `apps` (list) | open several apps |
| `url` | `url` | open a link. `{clipboard}` is replaced with the URL-encoded clipboard, so one item covers any search site |
| `folder` | `path` | open in Finder |
| `terminal` | `path`, optional `app` | open a folder in your terminal (top-level `terminal`) |
| `paste` | `text` | type a saved snippet into the front app, then restore your clipboard |
| `copy` | `text` | put text on the clipboard |
| `shell` | `command` | run with `zsh -lc`. The clipboard is in `$HALO_CLIPBOARD`, never pasted into the command |
| `applescript` | `script` | run with `osascript` |
| `shortcut` | `shortcut` | run an Apple Shortcut by name |
| `keys` | `keys` | press a key combo, e.g. `ctrl+cmd+q` |
| `clipboard` | `op` | transform the clipboard (see below) |
| `history` | – | your last copies as a sub-wheel. Pick one to copy it again |
| `screenshot` | `capture`: `selection` / `window` / `screen` / `text`, optional `toFile` | to the clipboard by default. `text` copies the text found in the area you select |
| `window` | `position`: `left` `right` `top` `bottom` `topLeft` `topRight` `bottomLeft` `bottomRight` `maximize` `center` | move the front window on the screen the pointer is on |
| `group` | `items` | a sub-wheel |
| `combo` | `steps` (items) | run several items in order |
| `copyFiles` / `copyPaths` | – | pick files and copy them (or their paths) |

Clipboard `op`s: `uppercase` `lowercase` `titleCase` `camelCase` `snakeCase` `kebabCase` `slugify` `trim` `plainText` `base64Encode` `base64Decode` `urlEncode` `urlDecode` `jsonFormat` `jsonMinify` `sortLines` `dedupeLines` `joinLines` `count` `cleanLink` `hexToRgb` `rgbToHex` `timestampToDate` `uuid` `password` `timestamp` `date` `time` `dateTime` `clear`.

The JSON ops keep key order and number spelling, because they re-indent the text rather than re-encoding it. Clipboard history stays in memory only and skips copies that password managers mark as concealed.

Recipes from Arc's gallery that need no special type:

```json
{ "title": "Dark Mode", "type": "applescript", "script": "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode" }
{ "title": "Volume Up", "type": "applescript", "script": "set volume output volume ((output volume of (get volume settings)) + 10)" }
{ "title": "Sleep", "type": "shell", "command": "pmset sleepnow" }
{ "title": "Screen Saver", "type": "shell", "command": "open -a ScreenSaverEngine" }
{ "title": "Ask ChatGPT", "type": "url", "url": "https://chatgpt.com/?q={clipboard}" }
{ "title": "YouTube", "type": "url", "url": "https://www.youtube.com/results?search_query={clipboard}" }
```

## Not included (vs Arc)

Left out: triggers other than hotkeys (hot corners, pointer shake), sounds, the iPhone remote (Arc Mirror), Create with AI, sharing menu packages, and the image and video converters. Use a `shell` item with `sips` or `ffmpeg` if you need conversion.
