import Foundation
import Testing
@testable import Halo

@Test func caseConversions() throws {
    #expect(try ClipboardOp.camelCase.apply(to: "hello big_world") == .replace("helloBigWorld"))
    #expect(try ClipboardOp.snakeCase.apply(to: "helloBigWorld") == .replace("hello_big_world"))
    #expect(try ClipboardOp.kebabCase.apply(to: "Hello Big World") == .replace("hello-big-world"))
    #expect(try ClipboardOp.slugify.apply(to: "Café au Lait!") == .replace("cafe-au-lait"))
    #expect(try ClipboardOp.trim.apply(to: "  a   b \n\t c  ") == .replace("a b\nc"))
}

@Test func encodings() throws {
    #expect(try ClipboardOp.base64Encode.apply(to: "hi there") == .replace("aGkgdGhlcmU="))
    #expect(try ClipboardOp.base64Decode.apply(to: "aGkgdGhlcmU") == .replace("hi there"))  // missing padding is fine
    #expect(throws: HaloError.self) { try ClipboardOp.base64Decode.apply(to: "%%%") }
    #expect(try ClipboardOp.urlEncode.apply(to: "a b&c=é") == .replace("a%20b%26c%3D%C3%A9"))
    #expect(try ClipboardOp.urlDecode.apply(to: "a%20b%26c") == .replace("a b&c"))
}

@Test func json() throws {
    let input = #"{"b":1.0,"a":[],"s":"x, {y}: \"z\"","n":{"k":[1,2]}}"#
    #expect(try ClipboardOp.jsonFormat.apply(to: input) == .replace("""
    {
      "b": 1.0,
      "a": [],
      "s": "x, {y}: \\"z\\"",
      "n": {
        "k": [
          1,
          2
        ]
      }
    }
    """))
    #expect(try ClipboardOp.jsonMinify.apply(to: "{ \"a\" : [ 1 , {} ] }") == .replace(#"{"a":[1,{}]}"#))
    #expect(throws: HaloError.self) { try ClipboardOp.jsonFormat.apply(to: "{nope}") }
}

@Test func linesColorsLinks() throws {
    #expect(try ClipboardOp.sortLines.apply(to: "b\na10\na2") == .replace("a2\na10\nb"))
    #expect(try ClipboardOp.dedupeLines.apply(to: "x\ny\nx") == .replace("x\ny"))
    #expect(try ClipboardOp.joinLines.apply(to: " a \n\n b ") == .replace("a b"))
    #expect(try ClipboardOp.hexToRgb.apply(to: "#f80") == .replace("rgb(255, 136, 0)"))
    #expect(try ClipboardOp.rgbToHex.apply(to: "rgba(255, 136, 0, 0.5)") == .replace("#FF8800"))
    #expect(try ClipboardOp.cleanLink.apply(to: "https://x.com/p?id=7&utm_source=tw&fbclid=abc")
            == .replace("https://x.com/p?id=7"))
    #expect(try ClipboardOp.count.apply(to: "one two\nthree") == .info("3 words · 13 characters · 2 lines"))
    #expect(try ClipboardOp.timestamp.apply(to: "", now: Date(timeIntervalSince1970: 1_700_000_000)) == .replace("1700000000"))
    #expect(throws: HaloError.self) { try ClipboardOp.uppercase.apply(to: "") }
}

@Test func keyCombos() {
    let combo = KeyCombo("opt+space")
    #expect(combo?.keyCode == 49 && combo?.option == true && combo?.command == false)
    #expect(KeyCombo("Ctrl + Cmd + Q")?.carbonModifiers == UInt32(0x1000 | 0x100))  // controlKey | cmdKey
    #expect(KeyCombo("cmd+nope") == nil)
    #expect(KeyCombo("cmd+a+b") == nil)
    #expect(KeyCombo("shift") == nil)
}

@Test func wedgeUnderPointer() {
    #expect(WheelGeometry.index(dx: 0, dy: 100, count: 4, deadZone: 30) == 0)    // up
    #expect(WheelGeometry.index(dx: 100, dy: 0, count: 4, deadZone: 30) == 1)    // right
    #expect(WheelGeometry.index(dx: 0, dy: -100, count: 4, deadZone: 30) == 2)   // down
    #expect(WheelGeometry.index(dx: -100, dy: 10, count: 4, deadZone: 30) == 3)  // left
    #expect(WheelGeometry.index(dx: -5, dy: 100, count: 8, deadZone: 30) == 0)   // just left of 12 o'clock wraps to 0
    #expect(WheelGeometry.index(dx: 5, dy: 5, count: 4, deadZone: 30) == nil)    // dead zone
}

@Test func windowFrames() {
    let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
    #expect(WindowMover.frame(for: .right, in: screen, current: .zero) == CGRect(x: 500, y: 0, width: 500, height: 800))
    #expect(WindowMover.frame(for: .topLeft, in: screen, current: .zero) == CGRect(x: 0, y: 400, width: 500, height: 400))
    #expect(WindowMover.frame(for: .center, in: screen, current: CGSize(width: 200, height: 100))
            == CGRect(x: 400, y: 350, width: 200, height: 100))
}

@Test func starterConfigIsValid() throws {
    let config = try JSONDecoder().decode(HaloConfig.self, from: Data(ConfigStore.starter.utf8))
    #expect(config.menus.count == 3)
    for menu in config.menus {
        #expect(menu.hotkey.map { KeyCombo($0) != nil } ?? true)
    }
}
