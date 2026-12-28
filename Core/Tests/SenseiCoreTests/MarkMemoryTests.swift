import Foundation
import Testing

@testable import SenseiCore

struct MarkMemoryTests {
    private let student = UUID()
    private let session = UUID()
    private let forgotKit = RecordedMark(
        mark: AttendanceMark(forgotKit: true), isManual: true, isLateAddition: false)

    @Test func nothingIsRememberedAtFirst() {
        #expect(MarkMemory().mark(of: student, in: session) == nil)
    }

    @Test func aMarkIsRememberedForItsStudentAndSessionOnly() {
        var memory = MarkMemory()
        memory.remember(forgotKit, of: student, in: session)

        #expect(memory.mark(of: student, in: session) == forgotKit)
        #expect(memory.mark(of: UUID(), in: session) == nil)
        #expect(memory.mark(of: student, in: UUID()) == nil)
        // The two ids are not interchangeable.
        #expect(memory.mark(of: session, in: student) == nil)
    }

    @Test func aStudentWithoutARecordReplacesAnOlderMemory() {
        var memory = MarkMemory()
        memory.remember(forgotKit, of: student, in: session)
        memory.remember(nil, of: student, in: session)

        #expect(memory == MarkMemory())
    }

    @Test func forgettingLeavesTheOtherSessions() {
        let other = UUID()
        var memory = MarkMemory()
        memory.remember(forgotKit, of: student, in: session)
        memory.remember(forgotKit, of: student, in: other)
        memory.forget(student, in: session)

        #expect(memory.mark(of: student, in: session) == nil)
        #expect(memory.mark(of: student, in: other) == forgotKit)
    }
}
