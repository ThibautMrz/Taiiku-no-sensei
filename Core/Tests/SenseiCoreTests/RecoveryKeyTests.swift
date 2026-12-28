import Foundation
import Testing

@testable import SenseiCore

/// Every group of 5 bits once, from 0 to 31: the whole alphabet in order.
private let alphabetBytes = Data([
  0x00, 0x44, 0x32, 0x14, 0xC7, 0x42, 0x54, 0xB6, 0x35, 0xCF,
  0x84, 0x65, 0x3A, 0x56, 0xD7, 0xC6, 0x75, 0xBE, 0x77, 0xDF,
])
private let alphabetText = "0123-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXYZ"

@Test func keyIsWrittenInEightGroupsOfFour() throws {
  let key = try #require(RecoveryKey(bytes: alphabetBytes))
  #expect(key.text == alphabetText)
  #expect(key.bytes == alphabetBytes)
  let zero = try #require(RecoveryKey(bytes: Data(count: 20)))
  #expect(zero.text == "0000-0000-0000-0000-0000-0000-0000-0000")
  let last = try #require(RecoveryKey(bytes: Data(repeating: 0xFF, count: 20)))
  #expect(last.text == "ZZZZ-ZZZZ-ZZZZ-ZZZZ-ZZZZ-ZZZZ-ZZZZ-ZZZZ")
}

@Test func everyKeyIsReadBackFromItsText() throws {
  for _ in 0..<200 {
    let bytes = Data((0..<20).map { _ in UInt8.random(in: 0...255) })
    let key = try #require(RecoveryKey(bytes: bytes))
    #expect(key.text.count == 39)
    #expect(RecoveryKey(text: key.text) == key)
    #expect(RecoveryKey(text: key.text)?.bytes == bytes)
  }
}

/// A piece of a larger piece of data does not start at index 0.
@Test func keyIsMadeFromASliceOfData() {
  let slice = (Data([1, 2, 3]) + alphabetBytes).dropFirst(3)
  #expect(RecoveryKey(bytes: slice)?.text == alphabetText)
}

@Test(arguments: [0, 16, 19, 21, 32])
func keyHasExactlyTwentyBytes(_ count: Int) {
  #expect(RecoveryKey(bytes: Data(count: count)) == nil)
}

@Test(arguments: [
  "0123456789abcdefghjkmnpqrstvwxyz",
  "  0123 4567 89AB CDEF\nGHJK MNPQ RSTV WXYZ \n",
  // What a keyboard or a text editor makes of dashes and spaces.
  "0123–4567—89AB‑CDEF−GHJK\u{00A0}MNPQ\u{202F}RSTV\tWXYZ",
  "O123-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXYZ",
  "oI23-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXYZ",
  "0l23-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXYZ",
])
func typedKeyIsUnderstood(_ text: String) {
  #expect(RecoveryKey(text: text)?.bytes == alphabetBytes)
}

@Test(arguments: [
  "", "0123", "0123-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXY", "0123-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXYZ0",
  // U is not in the alphabet, nor is any letter with an accent or any other sign.
  "0123-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXYU", "0123-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXYÉ",
  "0123_4567_89AB_CDEF_GHJK_MNPQ_RSTV_WXYZ", "0123-4567-89AB-CDEF-GHJK-MNPQ-RSTV-WXY٣",
])
func anythingElseIsNotAKey(_ text: String) {
  #expect(RecoveryKey(text: text) == nil)
}

@Test func lastGroupIsReadLikeTheKey() throws {
  let key = try #require(RecoveryKey(text: "0000-0000-0000-0000-0000-0000-0000-A10Z"))
  for typed in ["A10Z", "a10z", " aLoz ", "AI-OZ"] { #expect(key.endsWith(group: typed)) }
  for typed in ["", "A10", "10Z", "A10ZZ", "0000", "A11Z", "A10U", key.text] {
    #expect(!key.endsWith(group: typed))
  }
}

/// A key printed by mistake, in a log or in a failed test, says nothing.
@Test func keyIsNeverPrinted() throws {
  let key = try #require(RecoveryKey(bytes: alphabetBytes))
  var dumped = ""
  dump(key, to: &dumped)
  for text in ["\(key)", String(reflecting: key), "\([key])", "\(Optional(key) as Any)", dumped] {
    #expect(!text.contains("0123") && !text.contains("WXYZ") && !text.contains("20 bytes"))
  }
}
