import Combine
import XCTest
@testable import Nigate

final class PasswordAskPolicyTests: XCTestCase {
    override func tearDown() {
        PasswordMemory.forget()
        super.tearDown()
    }

    @MainActor
    func testAppModelPasswordPresenceUsesMemoryNotPreference() {
        PasswordMemory.remember("test-only")
        let model = AppModel(saveSettings: { _ in })
        XCTAssertTrue(model.hasRememberedPassword)
        model.settings.savePassword = false
        XCTAssertTrue(model.hasRememberedPassword)

        PasswordMemory.forget()
        model.settings.savePassword = true
        XCTAssertFalse(model.hasRememberedPassword)
        PasswordMemory.remember("")
        XCTAssertFalse(model.hasRememberedPassword)
    }

    @MainActor
    func testAppModelPublishesRememberAndBackgroundForget() {
        PasswordMemory.forget()
        let model = AppModel(saveSettings: { _ in })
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
            PasswordAskPolicy.decide(savePassword: true, remembered: "secret"),
            .useRemembered("secret")
        )
    }

    func testAskEveryTimeIgnoresMemory() {
        XCTAssertEqual(
            PasswordAskPolicy.decide(savePassword: false, remembered: "secret"),
            .prompt
        )
    }

    func testEmptyOrMissingMemoryStillPrompts() {
        XCTAssertEqual(
            PasswordAskPolicy.decide(savePassword: true, remembered: nil),
            .prompt
        )
        XCTAssertEqual(
            PasswordAskPolicy.decide(savePassword: true, remembered: ""),
            .prompt
        )
    }

    func testSessionMemoryDoesNotSurviveForget() {
        PasswordMemory.remember("secret")
        XCTAssertEqual(PasswordMemory.read(), "secret")
        PasswordMemory.forget()
        XCTAssertNil(PasswordMemory.read())
    }
}
