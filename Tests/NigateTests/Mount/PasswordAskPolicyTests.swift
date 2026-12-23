import Combine
import os
import XCTest
@testable import Nigate

/// 模拟两次运行共享的钥匙串，不接触实际登录钥匙串。
private struct TestPasswordKeychain: PasswordKeychain {
    private let item = OSAllocatedUnfairLock<String?>(initialState: nil)
    var denyChanges = false
    func hasItem() -> Bool { item.withLock { $0 != nil } }
    func read() -> String? { item.withLock { $0 } }
    func save(_ password: String) throws {
        if denyChanges { throw AppError.cancelled }
        item.withLock { $0 = password }
    }
    func delete() throws {
        if denyChanges { throw AppError.cancelled }
        item.withLock { $0 = nil }
    }
}

final class PasswordAskPolicyTests: XCTestCase {
    override func tearDown() {
        PasswordMemory.forget()
        super.tearDown()
    }

    @MainActor
    func testAppModelPasswordPresenceUsesMemoryNotPreference() {
        PasswordMemory.remember("test-only")
        let model = AppModel(settings: AppSettings(language: L10n.language), saveSettings: { _ in })
        XCTAssertTrue(model.hasRememberedPassword)
        model.settings.passwordRetention = .never
        XCTAssertTrue(model.hasRememberedPassword)

        PasswordMemory.forget()
        model.settings.passwordRetention = .temporary
        XCTAssertFalse(model.hasRememberedPassword)
        PasswordMemory.remember("")
        XCTAssertFalse(model.hasRememberedPassword)
    }

    @MainActor
    func testAppModelPublishesRememberAndBackgroundForget() {
        PasswordMemory.forget()
        let model = AppModel(settings: AppSettings(language: L10n.language), saveSettings: { _ in })
        XCTAssertFalse(model.hasRememberedPassword)
        let remembered = expectation(description: "缓存后刷新")
        let forgotten = expectation(description: "后台清除后刷新")
        let observation = model.objectWillChange.sink { _ in
            XCTAssertTrue(Thread.isMainThread)
            if model.hasRememberedPassword {
                remembered.fulfill()
            } else {
                forgotten.fulfill()
            }
        }
        defer { observation.cancel() }

        PasswordMemory.remember("test-only")
        wait(for: [remembered], timeout: 2)
        DispatchQueue.global().async { PasswordMemory.forget() }
        wait(for: [forgotten], timeout: 2)
        XCTAssertFalse(model.hasRememberedPassword)
    }

    func testRememberedPasswordIsUsedOnlyWhenSaveIsOn() {
        XCTAssertEqual(
            PasswordAskPolicy.decide(retention: .temporary, remembered: "secret"),
            .useRemembered("secret")
        )
    }

    func testAskEveryTimeIgnoresMemory() {
        XCTAssertEqual(
            PasswordAskPolicy.decide(retention: .never, remembered: "secret"),
            .prompt
        )
    }

    func testEmptyOrMissingMemoryStillPrompts() {
        XCTAssertEqual(
            PasswordAskPolicy.decide(retention: .temporary, remembered: nil),
            .prompt
        )
        XCTAssertEqual(
            PasswordAskPolicy.decide(retention: .temporary, remembered: ""),
            .prompt
        )
    }

    func testPresenceChecksDoNotExtendThirtyMinuteDeadline() {
        var cache = PasswordCache()
        let start = ContinuousClock.now
        cache.remember("test-only", at: start)
        XCTAssertTrue(cache.hasPassword(at: start + .seconds(1799)))
        XCTAssertNil(cache.read(at: start + .seconds(1800)))
        XCTAssertNil(cache.deadline)
    }

    func testActualUseRestartsTimeoutAndStaleExpiryCannotClearIt() {
        var cache = PasswordCache()
        let start = ContinuousClock.now
        let value = "  測試🔐 e\u{301}  "
        cache.remember(value, at: start)
        XCTAssertEqual(cache.read(at: start + .seconds(1200)).map { Array($0.utf8) }, Array(value.utf8))
        XCTAssertTrue(cache.hasPassword(at: start + .seconds(1800)))
        XCTAssertFalse(cache.hasPassword(at: start + .seconds(3000)))
        XCTAssertNil(cache.read(at: start + .seconds(3001)))
    }

    func testDisabledPreferenceSkipsDecryption() {
        func read() -> String? {
            XCTFail("关闭记住密码时不应读取缓存")
            return nil
        }
        XCTAssertEqual(PasswordAskPolicy.decide(retention: .never, remembered: read()), .prompt)
    }

    @MainActor
    func testLockCancelsPromptWithoutDisablingManualRemember() async {
        let model = AppModel(settings: AppSettings(passwordRetention: .temporary, language: L10n.language)) { _ in
            XCTFail("锁屏不应修改偏好")
        }
        PasswordMemory.remember("test-only")
        do {
            _ = try await model.requestPassword(for: .mount, owner: UUID()) {
                Task { @MainActor in model.sessionDidLock() }
                return PasswordSheetState(title: "Mock", retention: .temporary)
            }
            XCTFail("锁屏时不能返回密码")
        } catch AppError.cancelled {
        } catch {
            XCTFail("锁屏应取消请求：\(error)")
        }
        XCTAssertNil(model.passwordSheet)
        XCTAssertNil(PasswordMemory.read())
        XCTAssertEqual(model.settings.passwordRetention, .temporary)
        PasswordMemory.remember("new")
        XCTAssertEqual(PasswordMemory.read(), "new")
    }

    func testSessionCacheSurvivesIdleAndLockWithoutSchedulingExpiry() {
        let start = ContinuousClock.now
        var cache = PasswordCache()
        cache.remember("test-only", retention: .session, at: start)
        XCTAssertNil(cache.deadline)
        cache.sessionDidLock()
        XCTAssertEqual(cache.read(at: start + .seconds(86_400)), "test-only")
        XCTAssertNil(cache.deadline)
        cache.sessionDidLock()
        XCTAssertTrue(cache.hasPassword(at: start + .seconds(172_800)))
    }

    func testChangingMemoryPolicyDoesNotReviveExpiredPassword() {
        let start = ContinuousClock.now
        var cache = PasswordCache()
        cache.remember("expired", at: start)
        cache.changeRetention(to: .session, at: start + PasswordCache.idleTimeout)
        XCTAssertFalse(cache.hasEntry)
        cache.remember("new", at: start)
        cache.changeRetention(to: .session, at: start + .seconds(10))
        XCTAssertNil(cache.deadline)
        cache.changeRetention(to: .temporary, at: start + .seconds(3600))
        XCTAssertEqual(cache.deadline, start + .seconds(5400))
        cache.sessionDidLock()
        XCTAssertFalse(cache.hasEntry)
    }

    @MainActor
    func testSessionChoiceKeepsCurrentPasswordAcrossLockUntilDisabled() async throws {
        let keychain = TestPasswordKeychain()
        let model = AppModel(settings: AppSettings(language: L10n.language),
                             passwordStore: AdminPassword(keychain: keychain)) { _ in }
        try await model.applyPasswordRetention(.temporary, verified: "test-only")
        try await model.applyPasswordRetention(.session)
        model.sessionDidLock()
        XCTAssertTrue(model.hasRememberedPassword)
        let result = try await model.askPassword("", [:], for: .mount, owner: UUID())
        XCTAssertEqual(result, "test-only")
        XCTAssertFalse(keychain.hasItem())
        try await model.applyPasswordRetention(.never)
        XCTAssertFalse(model.hasRememberedPassword)
        XCTAssertNil(PasswordMemory.read())
    }

    @MainActor
    func testPermanentSurvivesLockAndRestartUntilManuallyForgotten() async throws {
        let keychain = TestPasswordKeychain()
        let model = AppModel(settings: AppSettings(language: L10n.language),
                             passwordStore: AdminPassword(keychain: keychain)) { _ in }
        try await model.applyPasswordRetention(.session, verified: "test-only")
        try await model.applyPasswordRetention(.permanent)
        XCTAssertNil(PasswordMemory.read())
        model.sessionDidLock()
        XCTAssertTrue(model.hasRememberedPassword)
        XCTAssertEqual(keychain.read(), "test-only")
        let relaunched = AppModel(settings: model.settings, passwordStore: AdminPassword(keychain: keychain)) { _ in }
        await relaunched.refreshPasswordPresence()
        XCTAssertTrue(relaunched.hasRememberedPassword)
        let result = try await relaunched.askPassword("", [:], for: .mount, owner: UUID())
        XCTAssertEqual(result, "test-only")
        try await relaunched.forgetPassword()
        XCTAssertFalse(keychain.hasItem())
        XCTAssertFalse(relaunched.hasRememberedPassword)
        XCTAssertEqual(relaunched.settings.passwordRetention, .permanent)
        try await relaunched.applyPasswordRetention(.permanent, verified: "replacement")
        XCTAssertEqual(keychain.read(), "replacement")
        try await relaunched.applyPasswordRetention(.temporary)
        XCTAssertFalse(keychain.hasItem())
        XCTAssertFalse(relaunched.hasRememberedPassword)
    }

    @MainActor
    func testKeychainDenialDoesNotClaimSuccessOrChangePreference() async throws {
        var keychain = TestPasswordKeychain()
        try keychain.save("original")
        keychain.denyChanges = true
        let model = AppModel(settings: AppSettings(passwordRetention: .permanent, language: L10n.language),
                             passwordStore: AdminPassword(keychain: keychain)) { _ in XCTFail("不能更改偏好") }
        await model.refreshPasswordPresence()
        do {
            try await model.applyPasswordRetention(.never)
            XCTFail("删除被拒绝时不应成功")
        } catch AppError.cancelled {}
        do {
            try await model.applyPasswordRetention(.permanent, verified: "replacement")
            XCTFail("保存被拒绝时不应成功")
        } catch AppError.cancelled {}
        XCTAssertTrue(model.hasRememberedPassword)
        XCTAssertEqual(model.settings.passwordRetention, .permanent)
        XCTAssertEqual(keychain.read(), "original")
        XCTAssertFalse(model.passwordStorageBusy)
        XCTAssertFalse(PasswordMemory.hasPassword)
    }

    @MainActor
    func testFreshProfileCannotAccessRegularKeychain() async throws {
        let keychain = TestPasswordKeychain()
        try keychain.save("regular")
        let fresh = AdminPassword(isFresh: true, keychain: keychain)
        let present = await fresh.hasPermanentPassword()
        let value = try await fresh.readPermanent()
        XCTAssertFalse(present)
        XCTAssertNil(value)
        do {
            try await fresh.savePermanent("temporary")
            XCTFail("临时配置不能写入永久条目")
        } catch AppError.cancelled {}
        try await fresh.deletePermanent()
        XCTAssertEqual(keychain.read(), "regular")
    }

    func testSessionMemoryDoesNotSurviveForget() {
        PasswordMemory.remember("secret", retention: .session)
        XCTAssertEqual(PasswordMemory.read(), "secret")
        PasswordMemory.forget()
        XCTAssertNil(PasswordMemory.read())
    }
}
