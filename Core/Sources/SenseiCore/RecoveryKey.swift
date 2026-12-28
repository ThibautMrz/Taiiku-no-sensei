import Foundation

/// The key that opens the backups: 160 random bits, which the teacher keeps on
/// paper. It is written in the base 32 of Crockford, whose letters are hard to
/// mistake for a digit.
public struct RecoveryKey: Equatable, Sendable {
    public let bytes: Data

    private static let byteCount = 20
    private static let groupSize = 4
    private static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")

    /// Nil unless there are 20 bytes.
    public init?(bytes: Data) {
        guard bytes.count == Self.byteCount else { return nil }
        // Copied, so that the first index is 0.
        self.bytes = Data(bytes)
    }

    /// Reads a key typed by hand: spaces, dashes and small letters are accepted,
    /// O counts as 0, I and L as 1. Nil when it is not a whole key.
    public init?(text: String) {
        guard let values = Self.values(of: text) else { return nil }
        var bytes = Data()
        var buffer = 0
        var bitCount = 0
        for value in values {
            buffer = buffer << 5 | value
            bitCount += 5
            if bitCount >= 8 {
                bitCount -= 8
                bytes.append(UInt8(buffer >> bitCount))
                buffer &= (1 << bitCount) - 1
            }
        }
        // 160 bits are 32 characters exactly: none is left over.
        guard bitCount == 0 else { return nil }
        self.init(bytes: bytes)
    }

    /// Eight groups of four characters, separated by dashes.
    public var text: String { groups.joined(separator: "-") }

    /// The eight groups, to lay them out.
    public var groups: [String] {
        var characters: [Character] = []
        var buffer = 0
        var bitCount = 0
        for byte in bytes {
            buffer = buffer << 8 | Int(byte)
            bitCount += 8
            while bitCount >= 5 {
                bitCount -= 5
                characters.append(Self.alphabet[buffer >> bitCount])
                buffer &= (1 << bitCount) - 1
            }
        }
        return stride(from: 0, to: characters.count, by: Self.groupSize).map {
            String(characters[$0..<$0 + Self.groupSize])
        }
    }

    /// Whether `group` is the last one, typed again to show that the key was noted.
    public func endsWith(group: String) -> Bool {
        guard let typed = Self.values(of: group), let last = groups.last else { return false }
        return typed == Self.values(of: last)
    }

    /// The value of each character, or nil when one is not in the alphabet.
    private static func values(of text: String) -> [Int]? {
        var values: [Int] = []
        for character in text where !isSeparator(character) {
            // Checked first: some other letters become A to Z once in capitals.
            guard character.isASCII else { return nil }
            let read: Character =
                switch character.uppercased() {
                case "O": "0"
                case "I", "L": "1"
                case let other: Character(other)
                }
            guard let value = alphabet.firstIndex(of: read) else { return nil }
            values.append(value)
        }
        return values
    }

    /// Spaces, and the dashes a keyboard or a text editor puts instead of "-".
    private static func isSeparator(_ character: Character) -> Bool {
        character.isWhitespace
            || character.unicodeScalars.allSatisfy {
                $0.properties.generalCategory == .dashPunctuation || $0 == "\u{2212}"
            }
    }
}

/// Printed by mistake, in a log or in a failed test, a key says nothing.
extension RecoveryKey: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "RecoveryKey" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}
