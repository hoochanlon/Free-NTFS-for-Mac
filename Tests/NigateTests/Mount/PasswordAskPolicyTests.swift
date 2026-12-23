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
        model.settings.rememberPassword = false
        XCTAssertTrue(model.hasRememberedPassword)

        model.persist()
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
        XCTAssertEqual(PasswordAskPolicy.decide(remember: true, remembered: "secret"), .useRemembered("secret"))
        XCTAssertEqual(PasswordAskPolicy.decide(remember: false, remembered: "secret"), .prompt)
    }

    func testEmptyOrMissingMemoryStillPrompts() {
        XCTAssertEqual(PasswordAskPolicy.decide(remember: true, remembered: nil), .prompt)
        XCTAssertEqual(PasswordAskPolicy.decide(remember: true, remembered: ""), .prompt)
    }

    func testSessionCachePreservesExactUTF8AndReplacesEntry() {
        var cache = PasswordCache()
        let value = "  測試🔐 e\u{301}  "
        cache.remember(value)
        XCTAssertTrue(cache.hasEntry)
        XCTAssertEqual(cache.read().map { Array($0.utf8) }, Array(value.utf8))
        cache.remember("new")
        XCTAssertEqual(cache.read(), "new")
        cache.remember("")
        XCTAssertFalse(cache.hasEntry)
        XCTAssertNil(cache.read())
    }

    func testDisabledPreferenceSkipsDecryption() {
        func read() -> String? {
            XCTFail("关闭记住密码时不应读取缓存")
            return nil
        }
        XCTAssertEqual(PasswordAskPolicy.decide(remember: false, remembered: read()), .prompt)
    }

    @MainActor
    func testLockCancelsPromptButPreservesRememberedPassword() async {
        let model = AppModel(settings: AppSettings(language: L10n.language)) { _ in
            XCTFail("锁屏不应修改偏好")
        }
        PasswordMemory.remember("test-only")
        do {
            _ = try await model.requestPassword(for: .mount, owner: UUID()) {
                Task { @MainActor in model.sessionDidLock() }
                return PasswordSheetState(title: "Mock", remember: true, retention: .session)
            }
            XCTFail("锁屏时不能返回密码")
        } catch AppError.cancelled {
        } catch {
            XCTFail("锁屏应取消请求：\(error)")
        }
        XCTAssertNil(model.passwordSheet)
        XCTAssertEqual(PasswordMemory.read(), "test-only")
        XCTAssertTrue(model.settings.rememberPassword)
    }

    @MainActor
    func testUncheckedOnlyUsesCurrentPasswordAndIgnoresPickerChanges() async throws {
        for mode in PasswordRetention.allCases {
            let keychain = TestPasswordKeychain()
            var saved = AppSettings(passwordRetention: mode, language: L10n.language)
            let model = AppModel(settings: saved, passwordStore: AdminPassword(keychain: keychain)) { saved = $0 }
            let other: PasswordRetention = mode == .session ? .permanent : .session
            try await model.applyVerifiedPassword("once", remember: false, retention: other)
            XCTAssertFalse(saved.rememberPassword)
            XCTAssertEqual(saved.passwordRetention, mode)
            XCTAssertFalse(PasswordMemory.hasPassword)
            XCTAssertFalse(keychain.hasItem())
            try await model.applyVerifiedPassword("remembered", remember: true, retention: mode)
            XCTAssertTrue(saved.rememberPassword)
            XCTAssertEqual(saved.passwordRetention, mode)
            XCTAssertEqual(PasswordMemory.read(), mode == .session ? "remembered" : nil)
            XCTAssertEqual(keychain.read(), mode == .permanent ? "remembered" : nil)
            try await model.forgetPassword()
        }
    }

    @MainActor
    func testSessionChoiceKeepsCurrentPasswordAcrossLockUntilForgotten() async throws {
        let keychain = TestPasswordKeychain()
        let model = AppModel(settings: AppSettings(language: L10n.language),
                             passwordStore: AdminPassword(keychain: keychain)) { _ in }
        try await model.applyVerifiedPassword("test-only", remember: true, retention: .session)
        model.sessionDidLock()
        XCTAssertTrue(model.hasRememberedPassword)
        let result = try await model.askPassword("", [:], for: .mount, owner: UUID())
        XCTAssertEqual(result, "test-only")
        XCTAssertFalse(keychain.hasItem())
        try await model.forgetPassword()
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
        try await relaunched.applyPasswordRetention(.session)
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
            try await model.applyPasswordRetention(.session)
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
        PasswordMemory.remember("secret")
        XCTAssertEqual(PasswordMemory.read(), "secret")
        PasswordMemory.forget()
        XCTAssertNil(PasswordMemory.read())
    }
}
