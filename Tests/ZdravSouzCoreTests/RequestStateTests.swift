//
//  RequestStateTests.swift
//  ZdravSouzCoreTests
//
//  Created by Egor Griva on 18.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import XCTest
@testable import ZdravSouzCore

final class RequestStateTests: XCTestCase {
    func testFailureEndsLoadingAndAllowsRetry() {
        let state = RequestState<String>()
        let first = state.begin(timeout: 0)
        XCTAssertTrue(state.isBusy)
        state.finish(first, .failure(AppError.timedOut))
        XCTAssertEqual(state.phase, .error)
        XCTAssertFalse(state.isBusy)
        let retry = state.begin(timeout: 0)
        state.finish(retry, .success("profile"))
        XCTAssertEqual(state.value, "profile")
        XCTAssertEqual(state.phase, .loaded)
        XCTAssertNil(state.error)
    }
    func testFailureWhileSavingKeepsDraftValueAndNeverReportsSuccess() {
        let state = RequestState<String>()
        state.finish(state.begin(timeout: 0), .success("draft"))
        let saving = state.begin(.saving, timeout: 0)
        var successes = 0
        state.onChange = { [weak state] in if state?.phase == .loaded { successes += 1 } }
        state.finish(saving, .failure(AppError.timedOut))
        XCTAssertEqual(successes, 0)
        XCTAssertEqual(state.value, "draft")
        XCTAssertFalse(state.isBusy)
    }
    func testOnlyFirstSaveCompletionCanTriggerNavigation() {
        let state = RequestState<Void>()
        var successCount = 0
        state.onChange = { [weak state] in if state?.phase == .loaded { successCount += 1 } }
        let token = state.begin(.saving, timeout: 0)
        XCTAssertTrue(state.finish(token, .success(())))
        XCTAssertFalse(state.finish(token, .success(())))
        XCTAssertEqual(successCount, 1)
    }
    func testStaleRefreshCannotOverwriteNewerResults() {
        let state = RequestState<[String]>()
        let old = state.begin(timeout: 0)
        let new = state.begin(timeout: 0)
        state.finish(new, .success(["new"]))
        XCTAssertFalse(state.finish(old, .success(["old"])))
        XCTAssertEqual(state.value, ["new"])
    }
    func testEmptyResponseIsACompletedState() {
        let state = RequestState<[String]>()
        state.finish(state.begin(timeout: 0), .success([]), isEmpty: { $0.isEmpty })
        XCTAssertEqual(state.phase, .empty)
        XCTAssertFalse(state.isBusy)
    }
    func testTimeoutUnblocksSavingAndIgnoresLateSuccess() {
        let state = RequestState<Void>()
        let token = state.begin(.saving, timeout: 0)
        state.expire(token)
        XCTAssertEqual(state.phase, .error)
        XCTAssertFalse(state.isBusy)
        XCTAssertFalse(state.finish(token, .success(())))
    }
    func testOldDeadlineCannotExpireARetry() {
        let state = RequestState<String>()
        let old = state.begin(timeout: 0)
        let current = state.begin(timeout: 0)
        state.expire(old)
        XCTAssertTrue(state.isCurrent(current))
        state.finish(current, .success("ok"))
        XCTAssertEqual(state.value, "ok")
    }
    func testClosingOrChangingSessionDiscardsPendingData() {
        let state = RequestState<String>()
        state.finish(state.begin(timeout: 0), .success("private profile"))
        let pending = state.begin(timeout: 0)
        state.reset()
        state.fail(AppError.signedOut)
        XCTAssertNil(state.value)
        XCTAssertFalse(state.finish(pending, .success("old account")))
        XCTAssertEqual(state.phase, .error)
    }
    func testDeadlineDoesNotRetainTheScreenState() {
        weak var reference: RequestState<String>?
        do {
            let state = RequestState<String>()
            reference = state
            state.begin(timeout: 30)
        }
        XCTAssertNil(reference)
    }
    func testMissingProfileCompletesAsEmptyInsteadOfLeavingSpinner() {
        let state = RequestState<String?>()
        state.finish(state.begin(timeout: 0), .success(nil), isEmpty: { $0 == nil })
        XCTAssertEqual(state.phase, .empty)
        XCTAssertFalse(state.isBusy)
    }

}
