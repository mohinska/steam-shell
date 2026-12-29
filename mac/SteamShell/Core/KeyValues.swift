import Foundation

/// The text format of Steam's own files (`.vdf`, `.acf`): quoted keys with a quoted value or a block in braces.
indirect enum KeyValues: Equatable {
    case text(String)
    case block([String: KeyValues])

    subscript(key: String) -> KeyValues? {
        guard case .block(let items) = self else { return nil }
        return items[key]
    }

    var text: String? {
        if case .text(let value) = self { return value }
        return nil
    }

    var items: [String: KeyValues] {
        if case .block(let items) = self { return items }
        return [:]
    }

    static func parse(_ source: String) -> KeyValues {
        var tokens = Tokens(Array(source))
        return .block(readBlock(&tokens))
    }

    private static func readBlock(_ tokens: inout Tokens) -> [String: KeyValues] {
        var items: [String: KeyValues] = [:]
        while let token = tokens.next() {
            guard case .word(let key) = token else { return items } // a closing brace
            switch tokens.next() {
            case .word(let value): items[key] = .text(value)
            case .open: items[key] = .block(readBlock(&tokens))
            default: return items
            }
        }
        return items
    }

    private enum Token { case word(String), open, close }

    private struct Tokens {
        let signs: [Character]
        var at = 0
        init(_ signs: [Character]) { self.signs = signs }

        mutating func next() -> Token? {
            while at < signs.count {
                let sign = signs[at]
                at += 1
                switch sign {
                case "{": return .open
                case "}": return .close
                case "\"":
                    var word = ""
                    while at < signs.count, signs[at] != "\"" {
                        if signs[at] == "\\", at + 1 < signs.count { at += 1 }
                        word.append(signs[at])
                        at += 1
                    }
                    at += 1
                    return .word(word)
                case "/" where at < signs.count && signs[at] == "/":
                    while at < signs.count, !signs[at].isNewline { at += 1 }
                default: continue
                }
            }
            return nil
        }
    }
}
