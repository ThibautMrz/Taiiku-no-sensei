import Foundation
import Testing

@testable import Sensei

@MainActor
struct AppLockTests {
    /// Answers when the test says so, as a teacher would.
    private final class FakeAuthenticator: Authenticator {
        var canAuthenticate = true
        private(set) var askCount = 0
        private var answers: [CheckedContinuation<AuthenticationResult, Never>] = []

        func authenticate(reason: String) async -> AuthenticationResult {
            askCount += 1
            return await withCheckedContinuation { answers.append($0) }
        }

        func answer(_ result: AuthenticationResult) {
            answers.removeFirst().resume(returning: result)
        }

        var isWaiting: Bool { !answers.isEmpty }
    }

    private let key = "lock"
    private let defaults: UserDefaults
    private let device = FakeAuthenticator()

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "AppLockTests-\(UUID().uuidString)"))
    }

    /// As the app does when it opens.
    private func launch(on: Bool) -> AppLock {
        defaults.set(on, forKey: key)
        let lock = AppLock(authenticator: device, defaults: defaults, key: key)
        lock.phaseChanged(to: .active)
        return lock
    }

    private func answer(_ result: AuthenticationResult, to lock: AppLock) async {
        let attempt = lock.attempt
        // Never waits for ever: a run on a Mac is counted.
        for _ in 0..<10_000 where !device.isWaiting { await Task.yield() }
        guard device.isWaiting else {
            Issue.record("Nothing was asked")
            return
        }
        device.answer(result)
        await attempt?.value
    }

    private func unlocked() async -> AppLock {
        let lock = launch(on: true)
        await answer(.success, to: lock)
        return lock
    }

    // MARK: Before the recovery key

    /// What `checkOwner` answered.
    private final class Answers {
        var all: [AuthenticationResult] = []
    }

    @Test func theOwnerIsAskedForOnlyWhenTheLockIsOn() async {
        let results = Answers()
        let off = launch(on: false)
        off.checkOwner(reason: "Voir la clé") { results.all.append($0) }
        #expect(results.all == [.success])
        #expect(device.askCount == 0)

        let lock = await unlocked()
        for result in [AuthenticationResult.failure, .cancelled, .success] {
            results.all = []
            lock.checkOwner(reason: "Voir la clé") { results.all.append($0) }
            #expect(results.all.isEmpty)
            await answer(result, to: lock)
            #expect(results.all == [result])
        }
        #expect(lock.isEnabled)
        #expect(!lock.isLocked)
    }

    @Test func theAnswerIsForgottenOnceTheAppIsLocked() async {
        let lock = await unlocked()
        let results = Answers()
        lock.checkOwner(reason: "Voir la clé") { results.all.append($0) }
        lock.phaseChanged(to: .background)
        await answer(.success, to: lock)
        #expect(results.all.isEmpty)
        #expect(lock.isLocked)
        lock.checkOwner(reason: "Voir la clé") { results.all.append($0) }
        #expect(results.all.isEmpty)
    }

    @Test func aRemovedPasscodeIsToldBeforeTheKey() async {
        let lock = await unlocked()
        device.canAuthenticate = false
        let results = Answers()
        lock.checkOwner(reason: "Voir la clé") { results.all.append($0) }
        #expect(results.all.isEmpty)
        #expect(lock.cover == .passcodeRemoved)
        #expect(!lock.isEnabled)
    }

    // MARK: The setting

    @Test func theLockIsOffAtFirst() {
        let lock = AppLock(authenticator: device, defaults: defaults, key: key)
        #expect(!lock.isEnabled)
        for phase in [AppLock.Phase.active, .inactive, .background, .inactive, .active] {
            lock.phaseChanged(to: phase)
            #expect(lock.cover == .none)
        }
        #expect(lock.attempt == nil)
    }

    @Test func turningItOnNeedsASuccess() async {
        let lock = launch(on: false)
        lock.setEnabled(true)
        #expect(lock.isAuthenticating)
        #expect(!lock.isEnabled)
        #expect(lock.shownSetting)
        await answer(.success, to: lock)
        #expect(lock.isEnabled)
        #expect(lock.shownSetting)
        #expect(!lock.isLocked)
        #expect(lock.cover == .none)
        #expect(defaults.bool(forKey: key))
    }

    @Test(arguments: [AuthenticationResult.failure, .cancelled])
    func otherwiseItStaysOff(_ result: AuthenticationResult) async {
        let lock = launch(on: false)
        lock.setEnabled(true)
        await answer(result, to: lock)
        #expect(!lock.isEnabled)
        #expect(!lock.shownSetting)
        #expect(!defaults.bool(forKey: key))
        // A cancel is a choice: nothing went wrong.
        #expect(lock.hasFailed == (result == .failure))
    }

    @Test func aDeviceWithoutPasscodeCannotTurnItOn() {
        device.canAuthenticate = false
        let lock = launch(on: false)
        #expect(!lock.canAuthenticate)
        lock.setEnabled(true)
        #expect(!lock.isEnabled)
        #expect(!lock.isAuthenticating)
        #expect(lock.cover == .none)
        #expect(!defaults.bool(forKey: key))
    }

    @Test(arguments: [AuthenticationResult.success, .failure, .cancelled])
    func turningItOffNeedsASuccess(_ result: AuthenticationResult) async {
        let lock = await unlocked()
        lock.setEnabled(false)
        #expect(lock.isEnabled)
        #expect(!lock.shownSetting)
        await answer(result, to: lock)
        #expect(lock.isEnabled == (result != .success))
        #expect(defaults.bool(forKey: key) == (result != .success))
        #expect(!lock.isLocked)
        #expect(lock.cover == .none)
    }

    @Test func aSecondTapAsksNothingMore() async {
        let lock = launch(on: false)
        lock.setEnabled(true)
        lock.setEnabled(false)
        lock.setEnabled(true)
        await answer(.success, to: lock)
        #expect(device.askCount == 1)
        #expect(lock.isEnabled)
    }

    // MARK: Opening the app

    @Test func theAppOpensLockedAndAsksAtOnce() async {
        defaults.set(true, forKey: key)
        let lock = AppLock(authenticator: device, defaults: defaults, key: key)
        #expect(lock.isLocked)
        #expect(lock.cover == .plain)
        #expect(!lock.isAuthenticating)
        lock.phaseChanged(to: .active)
        #expect(lock.isAuthenticating)
        #expect(lock.cover == .plain)
        await answer(.success, to: lock)
        #expect(!lock.isLocked)
        #expect(lock.cover == .none)
        #expect(device.askCount == 1)
    }

    @Test(arguments: [AuthenticationResult.failure, .cancelled])
    func aRefusalLeavesAButton(_ result: AuthenticationResult) async {
        let lock = launch(on: true)
        await answer(result, to: lock)
        #expect(lock.isLocked)
        #expect(lock.cover == .locked)
        #expect(lock.hasFailed == (result == .failure))

        lock.unlock()
        #expect(!lock.hasFailed)
        await answer(.success, to: lock)
        #expect(!lock.isLocked)
        #expect(device.askCount == 2)
    }

    /// The authentication itself makes the app inactive, then active again.
    @Test(arguments: [AuthenticationResult.success, .cancelled])
    func theSheetOfTheSystemAsksOnlyOnce(_ result: AuthenticationResult) async {
        let lock = launch(on: true)
        lock.phaseChanged(to: .inactive)
        await answer(result, to: lock)
        // Inactive for some seconds more: the app switcher could still open.
        #expect(lock.cover == .plain)
        lock.phaseChanged(to: .active)
        #expect(!lock.isAuthenticating)
        #expect(lock.cover == (result == .success ? .none : .locked))
        #expect(device.askCount == 1)
    }

    // MARK: Leaving and coming back

    /// The notification centre, a picker of the system, the app switcher.
    @Test func anInactiveAppIsCoveredButNotLocked() async {
        let lock = await unlocked()
        lock.phaseChanged(to: .inactive)
        #expect(lock.cover == .plain)
        #expect(!lock.isLocked)
        lock.phaseChanged(to: .active)
        #expect(lock.cover == .none)
        #expect(device.askCount == 1)
    }

    @Test func theBackgroundLocks() async {
        let lock = await unlocked()
        lock.phaseChanged(to: .inactive)
        lock.phaseChanged(to: .background)
        #expect(lock.isLocked)
        #expect(lock.cover == .plain)
        lock.phaseChanged(to: .inactive)
        #expect(!lock.isAuthenticating)
        lock.phaseChanged(to: .active)
        #expect(lock.isAuthenticating)
        await answer(.success, to: lock)
        #expect(lock.cover == .none)
        #expect(device.askCount == 2)
    }

    /// The answer comes once the app has left: it opens nothing.
    @Test func anAnswerFromBeforeTheBackgroundIsForgotten() async {
        let lock = launch(on: true)
        lock.phaseChanged(to: .inactive)
        lock.phaseChanged(to: .background)
        await answer(.success, to: lock)
        #expect(lock.isLocked)
        lock.phaseChanged(to: .active)
        #expect(device.askCount == 1)
        await answer(.success, to: lock)
        #expect(!lock.isLocked)
        #expect(device.askCount == 2)
    }

    /// Back before the system gave its answer: one sheet at a time.
    @Test func aLateAnswerIsFollowedByANewDemand() async {
        let lock = launch(on: true)
        lock.phaseChanged(to: .background)
        lock.phaseChanged(to: .active)
        await answer(.cancelled, to: lock)
        #expect(lock.isAuthenticating)
        await answer(.success, to: lock)
        #expect(!lock.isLocked)
        #expect(device.askCount == 2)
    }

    @Test func leavingWhileChangingTheSettingChangesNothing() async {
        let off = launch(on: false)
        off.setEnabled(true)
        off.phaseChanged(to: .background)
        await answer(.success, to: off)
        #expect(!off.isEnabled)
        #expect(!off.isLocked)

        let on = await unlocked()
        on.setEnabled(false)
        on.phaseChanged(to: .background)
        await answer(.success, to: on)
        #expect(on.isEnabled)
        #expect(on.isLocked)
    }

    @Test func aLockedAppKeepsItsSetting() async {
        let lock = launch(on: true)
        await answer(.cancelled, to: lock)
        lock.setEnabled(false)
        #expect(!lock.isAuthenticating)
        #expect(lock.isEnabled)
    }

    // MARK: The passcode was removed

    @Test func withoutPasscodeTheTeacherGetsInAndIsTold() async {
        device.canAuthenticate = false
        let lock = launch(on: true)
        #expect(!lock.isLocked)
        #expect(!lock.isEnabled)
        #expect(!defaults.bool(forKey: key))
        #expect(lock.cover == .passcodeRemoved)
        // Told until it is read, even if the app is left meanwhile.
        lock.phaseChanged(to: .background)
        lock.phaseChanged(to: .active)
        #expect(lock.cover == .passcodeRemoved)
        lock.acknowledgeRemovedPasscode()
        #expect(lock.cover == .none)
        #expect(device.askCount == 0)
    }

    @Test func thePasscodeCanGoWhileTheAppIsAway() async {
        let lock = await unlocked()
        lock.phaseChanged(to: .background)
        device.canAuthenticate = false
        lock.phaseChanged(to: .active)
        #expect(!lock.isLocked)
        #expect(lock.cover == .passcodeRemoved)
    }

    @Test func thePasscodeCanGoBeforeTurningTheSettingOff() async {
        let lock = await unlocked()
        device.canAuthenticate = false
        lock.setEnabled(false)
        #expect(!lock.isEnabled)
        #expect(lock.cover == .passcodeRemoved)
    }

    // MARK: Demo

    private func demo(_ arguments: String...) -> AppLock? {
        DemoLock.appLock(for: ["Sensei"] + arguments, in: defaults)
    }

    @Test func demoArgumentsNeedTheDemoData() {
        #expect(demo("-lock-on", "-auth-ok") == nil)
    }

    @Test func theDemoIsUnlockedUnlessAsked() throws {
        #expect(try #require(demo("-demo", "-lock-on")).isLocked)
        #expect(try !#require(demo("-demo")).isEnabled)
        #expect(try !#require(demo("-demo", "-auth-ok")).isEnabled)
        #expect(try #require(demo("-demo", "-no-passcode")).canAuthenticate == false)
        #expect(!defaults.bool(forKey: AppLock.key))
    }

    /// Only a relaunch that also gives an authenticator finds the setting again.
    @Test func demoKeepReopensTheSetting() throws {
        _ = demo("-demo", "-lock-on")
        #expect(try #require(demo("-demo-keep", "-auth-ok")).isLocked)
        #expect(try !#require(demo("-demo-keep")).isEnabled)
        #expect(try !#require(demo("-demo-keep", "-auth-ok")).isEnabled)
    }

    @Test func demoAnswersFollowTheArguments() async {
        let device = DemoAuthenticator(["-auth-ok", "-auth-fails", "-auth-ok"], delay: .zero)
        var answers: [AuthenticationResult] = []
        for _ in 0..<4 { answers.append(await device.authenticate(reason: "")) }
        #expect(answers == [.success, .failure, .success, .success])
        #expect(await DemoAuthenticator([], delay: .zero).authenticate(reason: "") == .success)
    }
}
