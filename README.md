> [!IMPORTANT]
> **Halo lives on in Plinth.** The wheel is now one of ten parts of [Plinth](https://plinth.omgandhi.dev), a quiet app for the edges of your Mac.
>
> Halo itself gets no more updates. The copy you have keeps working and stays free, and version 0.2 can still be [downloaded here](https://github.com/Omgandhi18/halo/releases/latest). A new version of macOS may break it one day.

<p align="center">
  <img src="docs/hero.png" width="720" alt="Three Halo wheels: Haunted with a skeleton on the rim, a cartoon character with eyes and gloves, and a cherry blossom">
</p>

<h1 align="center">Halo</h1>

<p align="center">A pie-menu launcher for macOS. Hold a hotkey, point at a slice, let go.</p>

Halo lives in your menu bar. Press ⌃Space and a wheel of shortcuts opens around the pointer. Slices can open apps, links and folders, clean up what's on your clipboard, move windows, take screenshots or run your own scripts.

It also has six illustrated themes. In three of them, something with eyes watches where you point.

## Install

1. Download **Halo-0.2.dmg** from the [latest release](https://github.com/Omgandhi18/halo/releases/latest).
2. Open it and drag Halo to Applications.
3. Open Halo, then look for the small segmented wheel in the menu bar.

You need macOS 26 or later. The download is signed and notarized by Apple.

**To update**, quit Halo, download the new version and replace the old one.

**To uninstall**, turn off **Launch at login** in Settings, quit Halo from its menu bar icon, then delete Halo from Applications and the folder `~/.config/halo`.

### Permissions

Halo works without any permissions until a slice needs one, and macOS asks at that point.

| To do this | macOS asks for |
|---|---|
| paste text, press keys, move windows | Accessibility |
| take screenshots, copy text off the screen | Screen Recording |
| control another app with AppleScript | Automation, once per app |

### If ⌃Space does nothing

macOS uses ⌃Space to switch keyboard languages if you have more than one. Either turn that off in **System Settings → Keyboard → Keyboard Shortcuts → Input Sources**, or record a different hotkey in Halo's settings.

## Use

- **Hold, point, let go.** Hold the hotkey, move toward a slice and release to run it.
- **Or tap.** Tap the hotkey and the wheel stays open. Click a slice, press `1`–`9`, or use the arrow keys and Return.
- `Tab` and `Shift+Tab` switch menus.
- `Esc`, or a click in the centre, backs out of a group and then closes the wheel.

You start with three menus:

| Menu | Opens with | What's in it |
|---|---|---|
| Apps | ⌃Space | everyday apps, plus a Dev group with UUIDs, timestamps, JSON and Base64 |
| Clipboard | ⌃⌥V | your recent copies, web searches, plain text, clean links, change case, copy text off the screen |
| System | `Tab` from another menu | snap windows, screenshot, dark mode, mute, lock, sleep |

## Make it yours

Open **Settings** from the menu bar icon, or by opening Halo again from Spotlight. Changes apply straight away.

<img src="docs/settings.png" width="720" alt="Halo's Appearance settings, with a live preview of the Haunted theme above the theme gallery">

- **Menus:** add, reorder and delete menus, record hotkeys and edit each slice. Drag a slice by its handle to move it.
- **Appearance:** pick a theme, then change colours, background, sizes and labels if you like.
- **General:** launch at login, which terminal to use, and how many copies to remember.

### Illustrated themes

They're animated while the wheel is open, and stay still if you use Reduce Motion.

<img src="docs/themes.png" width="720" alt="The six illustrated themes: Sakura, Haunted, Pixel, Toon, Galaxy and Deep Sea">

### Plain themes

Each has a light and a dark version, and can follow your Mac. A sixth theme, System, is plain glass.

<img src="docs/plain-themes.png" width="720" alt="Midnight, Ember, Forest, Paper and Mono in light and dark">

## Privacy

Halo has no analytics and no account, and it makes no network requests of its own. Clipboard history is kept in memory only, and copies that password managers mark as private are skipped. A slice that searches the web opens your browser with the clipboard text in the link, so that text goes to the site you chose.

## Config file

Everything is saved in `~/.config/halo/config.json`, so you can back it up or copy it to another Mac. [docs/config.md](docs/config.md) lists every option, along with a few recipes.

## Working on Halo

To build Halo yourself you need Xcode 26 or later. It's built and tested with Xcode 27.3 on macOS 27.3.

```sh
git clone https://github.com/Omgandhi18/halo.git
cd halo
./scripts/install.sh
```

The script builds Halo, copies it to `~/Applications` and opens it. If you also have the downloaded copy, keep only one, or they'll compete for the same hotkeys.

Without an Apple Development certificate, your build is signed for your Mac only. That works fine, but macOS treats each rebuild as a new app. If pasting or window moves stop working after an update, remove Halo under **System Settings → Privacy & Security → Accessibility** and add it again. To avoid this, sign with your own certificate by passing your team ID:

```sh
HALO_TEAM=ABCDE12345 ./scripts/install.sh
```

Open `Halo.xcodeproj` in Xcode, or run the tests from a terminal. This needs no certificate:

```sh
xcodebuild test -project Halo.xcodeproj -scheme Halo CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
```

Quit the installed Halo before you run it from Xcode, or both copies will compete for the same hotkeys.

```
Sources/Halo/            app, wheel, actions, config
Sources/Halo/Settings/   the settings screens
Sources/Halo/Art/        the illustrated themes, one file each
Resources/               app icon (opens in Icon Composer), menu bar icon, Info.plist
Tests/HaloTests/         logic tests
```

Hot corners, sounds and sharing menus aren't included.

## Credits

Halo is in the spirit of Arc, the pie-menu launcher.

## License

[MIT](LICENSE)
