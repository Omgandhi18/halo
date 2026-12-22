import Foundation

/// Pure text transforms behind the `clipboard` item type.
enum ClipboardOp: String, Codable, CaseIterable {
    case uppercase, lowercase, titleCase, camelCase, snakeCase, kebabCase, slugify, trim, plainText
    case base64Encode, base64Decode, urlEncode, urlDecode, jsonFormat, jsonMinify
    case sortLines, dedupeLines, joinLines, count, cleanLink, hexToRgb, rgbToHex, timestampToDate
    case uuid, password, timestamp, date, time, dateTime, clear

    enum Output: Equatable {
        case replace(String)  // becomes the new clipboard
        case info(String)     // shown, clipboard untouched
    }

    private static let passwordLength = 20
    private static let passwordCharacters = Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%^&*-_=+")
    private static let millisecondThreshold = 1e11  // larger values are taken as milliseconds
    private static let trackingParams: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "igshid", "igsh", "si", "yclid",
        "mc_cid", "mc_eid", "_hsenc", "_hsmi", "ref_src", "ref_url", "spm", "share_id",
    ]

    private var makesNewText: Bool { [.uuid, .password, .timestamp, .date, .time, .dateTime, .clear].contains(self) }

    func apply(to input: String, now: Date = .now) throws -> Output {
        if !makesNewText && input.isEmpty { throw HaloError("Clipboard has no text") }
        switch self {
        case .uppercase: return .replace(input.uppercased())
        case .lowercase: return .replace(input.lowercased())
        case .titleCase: return .replace(input.capitalized)
        case .camelCase:
            let words = Self.words(input)
            guard let first = words.first else { throw HaloError("No words to convert") }
            return .replace(first.lowercased() + words.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }.joined())
        case .snakeCase: return .replace(Self.words(input).map { $0.lowercased() }.joined(separator: "_"))
        case .kebabCase: return .replace(Self.words(input).map { $0.lowercased() }.joined(separator: "-"))
        case .slugify:
            let folded = input.folding(options: .diacriticInsensitive, locale: nil)
            return .replace(Self.words(folded).map { $0.lowercased() }.joined(separator: "-"))
        case .trim:
            let lines = input.components(separatedBy: .newlines)
                .map { $0.split(whereSeparator: { $0 == " " || $0 == "\t" }).joined(separator: " ") }
            return .replace(lines.joined(separator: "\n").trimmed)
        case .plainText: return .replace(input)  // writing a bare string drops the rich-text flavours
        case .base64Encode: return .replace(Data(input.utf8).base64EncodedString())
        case .base64Decode:
            var b64 = input.trimmed
            b64 += String(repeating: "=", count: (4 - b64.count % 4) % 4)
            guard let data = Data(base64Encoded: b64), let text = String(data: data, encoding: .utf8) else {
                throw HaloError("Clipboard isn't Base64 text")
            }
            return .replace(text)
        case .urlEncode: return .replace(input.urlComponentEncoded)
        case .urlDecode:
            guard let text = input.removingPercentEncoding else { throw HaloError("Clipboard isn't URL-encoded") }
            return .replace(text)
        case .jsonFormat, .jsonMinify:
            guard (try? JSONSerialization.jsonObject(with: Data(input.utf8), options: .fragmentsAllowed)) != nil else {
                throw HaloError("Clipboard isn't valid JSON")
            }
            return .replace(Self.reformatJSON(input, pretty: self == .jsonFormat))
        case .sortLines:
            return .replace(input.components(separatedBy: .newlines).sorted { $0.localizedStandardCompare($1) == .orderedAscending }.joined(separator: "\n"))
        case .dedupeLines:
            var seen = Set<String>()
            return .replace(input.components(separatedBy: .newlines).filter { seen.insert($0).inserted }.joined(separator: "\n"))
        case .joinLines:
            return .replace(input.components(separatedBy: .newlines).map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " "))
        case .count:
            let words = input.split(whereSeparator: \.isWhitespace).count
            let lines = input.components(separatedBy: .newlines).count
            return .info("\(words) words · \(input.count) characters · \(lines) lines")
        case .cleanLink:
            guard var parts = URLComponents(string: input.trimmed), parts.scheme != nil else { throw HaloError("Clipboard isn't a link") }
            parts.queryItems = parts.queryItems?.filter {
                let name = $0.name.lowercased()
                return !name.hasPrefix("utm_") && !Self.trackingParams.contains(name)
            }
            if parts.queryItems?.isEmpty == true { parts.queryItems = nil }
            guard let link = parts.string else { throw HaloError("Couldn't rebuild the link") }
            return .replace(link)
        case .hexToRgb:
            var hex = input.trimmed.replacingOccurrences(of: "#", with: "")
            if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
            guard hex.count == 6, let value = UInt32(hex, radix: 16) else { throw HaloError("Clipboard isn't a hex color") }
            return .replace("rgb(\(value >> 16 & 0xFF), \(value >> 8 & 0xFF), \(value & 0xFF))")
        case .rgbToHex:
            let numbers = input.split { !$0.isNumber }.compactMap { Int($0) }
            guard numbers.count >= 3, numbers.prefix(3).allSatisfy({ (0...255).contains($0) }) else {
                throw HaloError("Clipboard isn't an RGB color")
            }
            return .replace(String(format: "#%02X%02X%02X", numbers[0], numbers[1], numbers[2]))
        case .timestampToDate:
            guard let value = Double(input.trimmed) else { throw HaloError("Clipboard isn't a Unix timestamp") }
            let seconds = value > Self.millisecondThreshold ? value / 1000 : value
            return .info(Date(timeIntervalSince1970: seconds).formatted(date: .abbreviated, time: .standard))
        case .uuid: return .replace(UUID().uuidString.lowercased())
        case .password: return .replace(String((0..<Self.passwordLength).map { _ in Self.passwordCharacters.randomElement()! }))
        case .timestamp: return .replace(String(Int(now.timeIntervalSince1970)))
        case .date: return .replace(now.formatted(date: .abbreviated, time: .omitted))
        case .time: return .replace(now.formatted(date: .omitted, time: .shortened))
        case .dateTime: return .replace(now.formatted(date: .abbreviated, time: .shortened))
        case .clear: return .replace("")
        }
    }

    /// Splits on anything that isn't a letter or digit, and on lower→upper camel boundaries.
    static func words(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        var previous: Character?
        for ch in text {
            if ch.isLetter || ch.isNumber {
                if ch.isUppercase, let previous, previous.isLowercase || previous.isNumber, !current.isEmpty {
                    words.append(current)
                    current = ""
                }
                current.append(ch)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
            previous = ch
        }
        if !current.isEmpty { words.append(current) }
        return words
    }

    /// Re-indents (or collapses) already-valid JSON without parsing it, so key order and number spelling survive.
    static func reformatJSON(_ json: String, pretty: Bool) -> String {
        let chars = Array(json)
        var out = ""
        var depth = 0
        var inString = false
        var escaped = false
        func newline() { out += "\n" + String(repeating: "  ", count: depth) }
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            i += 1
            if inString {
                out.append(ch)
                if escaped { escaped = false } else if ch == "\\" { escaped = true } else if ch == "\"" { inString = false }
                continue
            }
            switch ch {
            case "\"":
                inString = true
                out.append(ch)
            case let c where c.isWhitespace:
                break
            case "{", "[":
                out.append(ch)
                var j = i
                while j < chars.count, chars[j].isWhitespace { j += 1 }
                if j < chars.count, chars[j] == "}" || chars[j] == "]" {
                    out.append(chars[j])  // keep {} and [] on one line
                    i = j + 1
                } else if pretty {
                    depth += 1
                    newline()
                }
            case "}", "]":
                if pretty {
                    depth -= 1
                    newline()
                }
                out.append(ch)
            case ",":
                out.append(ch)
                if pretty { newline() }
            case ":":
                out += pretty ? ": " : ":"
            default:
                out.append(ch)
            }
        }
        return out
    }
}
