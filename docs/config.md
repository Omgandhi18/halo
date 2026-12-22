# Config file

You don't need to touch this file: everything in it can be changed in **Settings**. It's here for backups, scripts and people who prefer text.

Settings are stored in `~/.config/halo/config.json`, and you can still edit it by hand. Halo picks up your edits the next time you press a hotkey or open Settings, and rewrites the formatting when you next change something there. If the JSON is invalid, Halo shows the error, keeps the last good config and never saves over the file.

```json
{
  "radius": 150,
  "terminal": "Terminal",
  "historySize": 8,
  "theme": { "background": "solid", "mode": "system", "palette": "midnight", "iconSize": 30, "showLabels": true },
  "menus": [
    { "name": "Apps", "hotkey": "ctrl+space", "items": [ { "title": "Safari", "type": "app", "app": "Safari" } ] }
  ]
}
```

## Hotkeys

Hotkeys look like `opt+space`, `ctrl+opt+v` or `cmd+shift+1`. Modifiers are `cmd`, `opt`, `ctrl` and `shift`. Keys are letters, digits, punctuation, `space`, `return`, `tab`, `esc`, `delete`, the arrows and `f1`–`f12`. A menu doesn't need a hotkey; you can reach it with `Tab`.

## Theme

`background` is `glass`, `clear` or `solid`; `mode` is `system`, `light` or `dark`; `palette` is `midnight`, `ember`, `forest`, `paper` or `mono`, each with light and dark colours; `accent` and `tint` (`#RRGGBB`) replace the palette's colours; `art` is `sakura`, `haunted`, `pixel`, `toon`, `galaxy` or `ocean`, or left out for a plain disc. Every theme field is optional.

## Items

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

## Recipes

Things that need no special type:

```json
{ "title": "Dark Mode", "type": "applescript", "script": "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode" }
{ "title": "Volume Up", "type": "applescript", "script": "set volume output volume ((output volume of (get volume settings)) + 10)" }
{ "title": "Sleep", "type": "shell", "command": "pmset sleepnow" }
{ "title": "Screen Saver", "type": "shell", "command": "open -a ScreenSaverEngine" }
{ "title": "Ask ChatGPT", "type": "url", "url": "https://chatgpt.com/?q={clipboard}" }
{ "title": "YouTube", "type": "url", "url": "https://www.youtube.com/results?search_query={clipboard}" }
```
