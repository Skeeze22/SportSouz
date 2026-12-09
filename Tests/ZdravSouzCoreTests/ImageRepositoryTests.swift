//
//  ImageRepositoryTests.swift
//  ZdravSouzCoreTests
//
//  Created by Egor Griva on 19.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import XCTest
@testable import ZdravSouzCore

final class ImageRepositoryTests: XCTestCase {
    private final class Source: ExerciseImageRepository {
        var callbacks: [(Result<Data, Error>) -> Void] = []
        var cancellations = 0
        func fetchImage(exerciseID: String, completion: @escaping (Result<Data, Error>) -> Void) -> RequestCancelling {
            callbacks.append(completion)
            return AnyRequestCancellation { [weak self] in self?.cancellations += 1 }
        }
    }
    func testCompletedImageIsCached() {
        let source = Source()
        let images = CachedImageRepository(upstream: source, validate: { !$0.isEmpty })
        let bytes = Data([1, 2, 3])
        images.fetchImage(exerciseID: "e") { _ in }
        source.callbacks[0](.success(bytes))
        let cached = expectation(description: "cached result")
        images.fetchImage(exerciseID: "e") { result in
            XCTAssertEqual(try? result.get(), bytes)
            cached.fulfill()
        }
        waitForExpectations(timeout: 1)
        XCTAssertEqual(source.callbacks.count, 1)
    }
    func testCorruptDataIsAnErrorAndIsNotCached() {
        let source = Source()
        let images = CachedImageRepository(upstream: source, validate: { _ in false })
        var rejected = false
        images.fetchImage(exerciseID: "e") { result in if case .failure = result { rejected = true } }
        source.callbacks[0](.success(Data([1])))
        XCTAssertTrue(rejected)
        images.fetchImage(exerciseID: "e") { _ in }
        XCTAssertEqual(source.callbacks.count, 2)
    }
    func testFailureCanBeRetriedWithoutCachingTheError() {
        let source = Source()
        let images = CachedImageRepository(upstream: source, validate: { _ in true })
        images.fetchImage(exerciseID: "e") { _ in }
        source.callbacks[0](.failure(AppError.timedOut))
        images.fetchImage(exerciseID: "e") { _ in }
        XCTAssertEqual(source.callbacks.count, 2)
    }
    func testCancellationStopsTransportAndDeliversOnlyOneResult() {
        let source = Source()
        let images = CachedImageRepository(upstream: source, validate: { _ in true })
        var results = 0
        let token = images.fetchImage(exerciseID: "e") { result in
            results += 1
            if case .success = result { XCTFail("A cancelled image must not be displayed") }
        }
        token.cancel(); token.cancel()
        source.callbacks[0](.success(Data([1])))
        XCTAssertEqual(source.cancellations, 1)
        XCTAssertEqual(results, 1)
        images.fetchImage(exerciseID: "e") { _ in }
        XCTAssertEqual(source.callbacks.count, 2)
    }
    func testCachedCallbackCanBeCancelledBeforeDelivery() {
        let source = Source()
        let images = CachedImageRepository(upstream: source, validate: { _ in true })
        images.fetchImage(exerciseID: "e") { _ in }
        source.callbacks[0](.success(Data([1])))
        var count = 0
        let token = images.fetchImage(exerciseID: "e") { result in
            count += 1
            if case .success = result { XCTFail("Cache callback was cancelled") }
        }
        token.cancel()
        let drained = expectation(description: "drain main queue")
        DispatchQueue.main.async { drained.fulfill() }
        waitForExpectations(timeout: 1)
        XCTAssertEqual(count, 1)
    }
    func testExpiredEntryIsRefetched() {
        let source = Source()
        var now = Date(timeIntervalSince1970: 0)
        let images = CachedImageRepository(upstream: source, now: { now }, validate: { _ in true })
        images.fetchImage(exerciseID: "e") { _ in }
        source.callbacks[0](.success(Data([1])))
        now = now.addingTimeInterval(301)
        images.fetchImage(exerciseID: "e") { _ in }
        XCTAssertEqual(source.callbacks.count, 2)
    }
    func testDuplicateTransportCallbackIsIgnored() {
        let source = Source()
        let images = CachedImageRepository(upstream: source, validate: { _ in true })
        var count = 0
        images.fetchImage(exerciseID: "e") { _ in count += 1 }
        source.callbacks[0](.success(Data([1])))
        source.callbacks[0](.success(Data([2])))
        XCTAssertEqual(count, 1)
    }
}
