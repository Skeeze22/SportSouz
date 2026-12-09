//
//  MVCModelTests.swift
//  ZdravSouzCoreTests
//
//  Created by Egor Griva on 18.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import XCTest
@testable import ZdravSouzCore

final class MVCModelTests: XCTestCase {
    private func data(_ string: String) -> Data { Data(string.utf8) }
    private func profile() throws -> UserProfile {
        try LegacyRecordCodec.profile(data("""
        {"name":"Анна Примерова","date":"01.01.1990","mail":"anna@example.com","gender":"Женщина","health":"Без ограничений","trener":"trainer-1"}
        """), userID: "user-1")
    }

    func testDraftKeepsLoadedGenderWithoutCheckboxInteraction() throws {
        let draft = ProfileDraft(profile: try profile())
        XCTAssertEqual(try ProfileValidator().validate(draft).gender, .female)
    }
    func testEditablePayloadCannotOverwriteTrainerOrPushToken() throws {
        let payload = try LegacyRecordCodec.profileFields(ProfileDraft(profile: profile()))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: payload) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), Set(["name", "date", "mail", "gender", "health"]))
        XCTAssertEqual(fields["gender"] as? String, "Женщина")
    }
    func testLegacyNoneTrainerIsAbsentInModel() throws {
        let value = try LegacyRecordCodec.profile(data("""
        {"name":"Анна","date":"01.01.1990","mail":"anna@example.com","gender":"Женщина","health":"Без ограничений","trener":"None"}
        """), userID: "user-1")
        XCTAssertNil(value.trainerID)
    }
    func testMalformedProfileReturnsError() {
        XCTAssertThrowsError(try LegacyRecordCodec.profile(data("{\"name\":12}"), userID: "user-1"))
    }
    func testValidationTrimsWholeDraft() throws {
        var draft = ProfileDraft(profile: try profile())
        draft.name = "  Анна \n"
        draft.email = " anna@example.com \n"
        let value = try ProfileValidator().validate(draft)
        XCTAssertEqual(value.name, "Анна")
        XCTAssertEqual(value.email, "anna@example.com")
    }
    func testWhitespaceOnlyRequiredValueFails() throws {
        var draft = ProfileDraft(profile: try profile())
        draft.health = " \n "
        XCTAssertThrowsError(try ProfileValidator().validate(draft))
    }
    func testInvalidEmailFailsAsWholeValue() throws {
        var draft = ProfileDraft(profile: try profile())
        draft.email = "text anna@example.com trailing"
        XCTAssertThrowsError(try ProfileValidator().validate(draft))
    }
    func testScheduledRecordNormalizesNoneAndParsesStringPosition() throws {
        let value = try LegacyRecordCodec.scheduled(data("{\"info\":\"10 минут\",\"comment\":\"None\",\"position\":\"3\"}"), exerciseID: "walking")
        XCTAssertNil(value.comment)
        XCTAssertEqual(value.position, 3)
    }
    func testScheduledRecordAcceptsIntegerPositionAndRejectsInvalidPosition() throws {
        XCTAssertEqual(try LegacyRecordCodec.scheduled(data("{\"info\":\"10 минут\",\"position\":2}"), exerciseID: "walking").position, 2)
        XCTAssertThrowsError(try LegacyRecordCodec.scheduled(data("{\"info\":\"10 минут\",\"position\":\"bad\"}"), exerciseID: "walking"))
        XCTAssertThrowsError(try LegacyRecordCodec.scheduled(data("{\"info\":\"10 минут\",\"position\":0}"), exerciseID: "walking"))
    }
    func testJoinUsesIDInsteadOfCatalogOrderAndSupportsSparsePositions() throws {
        let day = try TrainingDay(year: 2026, month: 10, day: 23)
        let records = [ScheduledExerciseRecord(exerciseID: "b", assignment: "B", comment: nil, position: 9),
                       ScheduledExerciseRecord(exerciseID: "a", assignment: "A", comment: "Done", position: 3)]
        let catalog = [Exercise(id: "b", name: "Second", details: ""), Exercise(id: "a", name: "First", details: "")]
        let result = try TrainingListAssembler.assemble(records, exercises: catalog, day: day)
        XCTAssertEqual(result.map { $0.exercise.name }, ["First", "Second"])
        XCTAssertEqual(result.map { $0.assignment }, ["A", "B"])
        XCTAssertEqual(result.map { $0.day }, [day, day])
        XCTAssertEqual(result.map { $0.isCompleted }, [true, false])
    }
    func testDuplicatePositionsHaveDeterministicOrder() throws {
        let records = ["b", "a"].map { ScheduledExerciseRecord(exerciseID: $0, assignment: "", comment: nil, position: 1) }
        let catalog = ["a", "b"].map { Exercise(id: $0, name: $0, details: "") }
        let result = try TrainingListAssembler.assemble(records, exercises: catalog, day: TrainingDay(date: Date()))
        XCTAssertEqual(result.map { $0.id }, ["a", "b"])
    }
    func testMissingExerciseFailsInsteadOfShowingStaleCell() {
        let record = ScheduledExerciseRecord(exerciseID: "missing", assignment: "", comment: nil, position: 1)
        XCTAssertThrowsError(try TrainingListAssembler.assemble([record], exercises: [], day: TrainingDay(date: Date())))
    }
    func testLegacyDateRoundTripAndLeapDay() throws {
        let day = try TrainingDay(year: 2024, month: 2, day: 29)
        let path = LegacyTrainingDate.path(for: day)
        XCTAssertEqual(path, ["2024", "2", "58"])
        XCTAssertEqual(try LegacyTrainingDate.decode(year: path[0], month: path[1], doubledDay: path[2]), day)
    }
    func testLegacyDateRejectsOddKeysAndImpossibleDays() {
        XCTAssertThrowsError(try LegacyTrainingDate.decode(year: "2026", month: "2", doubledDay: "57"))
        XCTAssertThrowsError(try LegacyTrainingDate.decode(year: "2026", month: "2", doubledDay: "58"))
        XCTAssertThrowsError(try TrainingDay(year: 2026, month: 13, day: 1))
    }
    func testDayRoundTripsInDifferentTimeZones() throws {
        let day = try TrainingDay(year: 2026, month: 10, day: 23)
        for offset in [-11, 0, 7, 14] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: offset * 3600))
            let date = try XCTUnwrap(day.date(in: calendar))
            XCTAssertEqual(TrainingDay(date: date, calendar: calendar), day)
        }
    }

}
