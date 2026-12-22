import SwiftUI
import Foundation
import Testing
@testable import Halo

@Test func configSurvivesSaveAndLoad() throws {
    var config = try JSONDecoder().decode(HaloConfig.self, from: Data(ConfigStore.starter.utf8))
    config.theme = Theme(background: .solid, mode: .dark, palette: .ember, accent: "#112233", iconSize: 36, showLabels: false)
    let saved = try ConfigStore.encode(config)
    let loaded = try JSONDecoder().decode(HaloConfig.self, from: saved)
    #expect(try ConfigStore.encode(loaded) == saved)
    #expect(loaded.theme == config.theme)
    #expect(loaded.menus.map(\.items.count) == config.menus.map(\.items.count))
    #expect(loaded.menus[2].items[5].script == config.menus[2].items[5].script)  // quotes and escapes
    #expect(!String(decoding: saved, as: UTF8.self).contains(config.menus[0].id.uuidString))  // ids stay out of the file
}

@Test func themeFieldsAreOptional() throws {
    let theme = try JSONDecoder().decode(Theme.self, from: Data(##"{"accent":"#FF0000"}"##.utf8))
    #expect(theme == Theme(accent: "#FF0000"))
    #expect(throws: DecodingError.self) { try JSONDecoder().decode(Theme.self, from: Data(#"{"mode":"nope"}"#.utf8)) }
}

@Test func presetsKeepSizeAndLabels() {
    let mine = Theme(iconSize: 40, showLabels: false)
    let new = mine.applying(Theme.presets[1].theme)
    #expect(new.iconSize == 40 && !new.showLabels && new.palette == .midnight)
}

@Test func plainThemesHaveLightAndDark() throws {
    for preset in Theme.presets.dropFirst() {
        #expect(preset.theme.mode == .system)
        #expect(preset.theme.tintColor(.light) != preset.theme.tintColor(.dark))
    }
    #expect(Set(Theme.presets.compactMap(\.theme.palette)).count == Palette.allCases.count)

    // Light or dark is kept between plain themes, but not taken from an illustrated one.
    let dark = Theme(mode: .dark).applying(Theme.presets[4].theme)
    #expect(dark.mode == .dark && dark.palette == .paper)
    #expect(Theme.illustrated[0].theme.applying(Theme.presets[4].theme).mode == .system)
    #expect(dark.applying(Theme.illustrated[0].theme) == Theme.illustrated[0].theme)

    // A custom colour wins over the palette in both.
    let custom = Theme(palette: .paper, tint: "#112233")
    #expect(custom.tintColor(.light)?.hex == "#112233" && custom.tintColor(.dark)?.hex == "#112233")
}

@Test func oldPlainThemesGetAPalette() throws {
    func load(_ json: String) throws -> Theme { try JSONDecoder().decode(Theme.self, from: Data(json.utf8)) }
    let paper = try load(##"{"background":"solid","mode":"light","accent":"#D9822B","tint":"#F6F1E7"}"##)
    #expect(paper == Theme(background: .solid, mode: .light, palette: .paper))
    #expect(try load(##"{"accent":"#D9822B","tint":"#000000"}"##) == Theme(accent: "#D9822B", tint: "#000000"))
}

@Test func hexColors() {
    #expect(Color(hex: "#7C8CFF")?.hex == "#7C8CFF")
    #expect(Color(hex: "000000")?.hex == "#000000")
    #expect(Color(hex: "#12") == nil)
    #expect(Color(hex: "#GGGGGG") == nil)
    for preset in Theme.presets + Theme.illustrated {
        #expect(preset.theme.accent.map { Color(hex: $0) != nil } ?? true)
        #expect(preset.theme.tint.map { Color(hex: $0) != nil } ?? true)
    }
    for colors in Palette.allCases.flatMap({ [$0.colors(.light), $0.colors(.dark)] }) {
        #expect(Color(hex: colors.accent) != nil && Color(hex: colors.tint) != nil)
    }
}

@Test func artIsOptionalAndSaved() throws {
    let old = try JSONDecoder().decode(Theme.self, from: Data(#"{"background":"solid"}"#.utf8))
    #expect(old.art == nil)
    for preset in Theme.illustrated {
        let saved = try JSONDecoder().decode(Theme.self, from: JSONEncoder().encode(preset.theme))
        #expect(saved == preset.theme && saved.art != nil)
    }
    #expect(Set(Theme.illustrated.map(\.theme.art)).count == Art.allCases.count)
    #expect(Theme.illustrated[0].theme.applying(Theme.presets[0].theme).art == nil)
}

@Test func petalsLineUpWithSlices() {
    for count in 1...12 {
        let petals = Flower.petals(for: count)
        #expect(petals >= 5)
        let tip = Flower.rim(at: 0, petals: petals)
        for i in 0..<count {
            #expect(abs(Flower.rim(at: WheelGeometry.angle(of: i, count: count), petals: petals) - tip) < 0.0001)
        }
    }
}

@Test func editingNestedItems() {
    let leaf = Item(title: "leaf", type: .copy)
    let combo = Item(title: "combo", type: .combo, steps: [leaf])
    var items = [Item(title: "a", type: .history), Item(title: "group", type: .group, items: [combo])]
    #expect(items.find(leaf.id)?.title == "leaf")
    #expect(items.find(UUID()) == nil)
    var renamed = leaf
    renamed.title = "new"
    items.replace(renamed)
    #expect(items[1].items?[0].steps?[0].title == "new")
    #expect(items[0].title == "a")
}

@Test func reorderingItems() {
    var items = ["a", "b", "c", "d"].map { Item(title: $0, type: .copy) }
    let ids = items.map(\.id)
    let movedDown = items.move(ids[0], onto: ids[2])
    #expect(movedDown)
    #expect(items.map(\.title) == ["b", "c", "a", "d"])
    let movedUp = items.move(ids[3], onto: ids[1])
    #expect(movedUp)
    #expect(items.map(\.title) == ["d", "b", "c", "a"])
    let movedStranger = items.move(UUID(), onto: ids[1])
    #expect(!movedStranger && items.count == 4)
}

@Test func changingItemType() {
    var group = Item(title: "Dev", type: .group, items: [Item(title: "x", type: .history)])
    group.change(to: .clipboard)
    #expect(group.op == .uppercase && group.title == "Dev")
    group.change(to: .group)
    #expect(group.items?.count == 1)  // a mis-click doesn't lose the slices

    var app = Item(title: ItemType.app.name, type: .app, app: "Safari")
    app.change(to: .terminal)
    #expect(app.app == nil && app.title == ItemType.terminal.name)  // Safari must not become the terminal
}

@Test func keyComboText() {
    for text in ["ctrl+opt+v", "opt+shift+cmd+space", "f5", "ctrl+cmd+left"] {
        #expect(KeyCombo(text)?.text == text)
    }
    #expect(KeyCombo("cmd+enter") == KeyCombo("cmd+return"))
    #expect(KeyCombo("escape") == KeyCombo("esc") && KeyCombo("backspace") == KeyCombo("delete"))
    #expect(KeyCombo("ctrl+opt+v")?.display == "⌃⌥V")
    #expect(KeyCombo(keyCode: 49, modifiers: [.control, .capsLock]) == KeyCombo("ctrl+space"))
    #expect(KeyCombo(keyCode: 200, modifiers: .command) == nil)
    #expect(KeyCombo("ctrl+space")?.worksAsHotkey == true && KeyCombo("f5")?.worksAsHotkey == true)
    #expect(KeyCombo("shift+a")?.worksAsHotkey == false && KeyCombo("a")?.worksAsHotkey == false)
}

@Test func labels() {
    #expect(WindowPosition.topLeft.label == "Top Left")
    #expect(ClipboardOp.jsonFormat.label == "JSON Format")
    #expect(ClipboardOp.base64Encode.label == "Base64 Encode")
}
