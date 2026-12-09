//
//  BehaviorRegressionTests.swift
//  ZdravSouzCoreTests
//
//  Created by Egor Griva on 19.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import XCTest
@testable import ZdravSouzCore

final class BehaviorRegressionTests: XCTestCase {
    private func data(_ text: String) -> Data { Data(text.utf8) }
    private func draft() -> ProfileDraft {
        var value = ProfileDraft()
        value.name = "Анна Примерова"
        value.birthDateText = "01.01.1990"
        value.email = "anna@example.com"
        value.gender = .female
        value.health = "Без ограничений"
        return value
    }
    private func validator() throws -> ProfileValidator {
        let today = try XCTUnwrap(BirthDateCodec.parse("23.10.2026"))
        return ProfileValidator(now: { today })
    }

    func testIncompleteProfileCanBeReadAndCorrected() throws {
        let profile = try LegacyRecordCodec.profile(data("{\"name\":\"Анна\"}"), userID: "u")
        XCTAssertEqual(profile.email, "")
        XCTAssertEqual(profile.birthDateText, "")
        XCTAssertNil(profile.gender)
        XCTAssertThrowsError(try validator().validate(ProfileDraft(profile: profile)))
    }
    func testUnknownGenderIsNotSilentlyTreatedAsFemale() throws {
        let profile = try LegacyRecordCodec.profile(data("{\"gender\":\"unknown\"}"), userID: "u")
        XCTAssertNil(profile.gender)
    }
    func testWrongFieldTypesReturnRecoverableError() {
        for payload in ["{\"mail\":12}", "{\"gender\":[]}", "[]", "null", "not JSON"] {
            XCTAssertThrowsError(try LegacyRecordCodec.profile(data(payload), userID: "u"))
        }
    }
    func testTrainerWithNoNameDoesNotRequireStringSubscript() throws {
        let trainer = try LegacyRecordCodec.trainer(data("{}"), id: "t")
        XCTAssertNil(trainer.firstName.first)
        XCTAssertEqual(trainer.lastName, "")
    }
    func testWhitespaceAndNoneDoNotBecomeTrainerOrCommentIDs() throws {
        let profile = try LegacyRecordCodec.profile(data("{\"trener\":\"  None  \"}"), userID: "u")
        XCTAssertNil(profile.trainerID)
        let item = try LegacyRecordCodec.scheduled(data("{\"info\":\"10 минут\",\"position\":1,\"comment\":\"  \"}"), exerciseID: "e")
        XCTAssertNil(item.comment)
    }
    func testRussianPhoneFormatsNormalizeIdentically() throws {
        for input in ["+7 (999) 123-45-67", "8 (999) 123-45-67", "79991234567", "9991234567", " +7\u{00a0}999 123 45 67 "] {
            XCTAssertEqual(try PhoneNumberValidator().normalize(input), "+79991234567")
        }
    }
    func testInternationalPhoneRequiresExplicitPrefixAndAsciiDigits() throws {
        XCTAssertEqual(try PhoneNumberValidator().normalize("+44 20 7946 0958"), "+442079460958")
        for input in ["", "   ", "++79991234567", "+09991234567", "+7 999", "+1234567890123456", "999A123456Б", "+٧٩٩٩١٢٣٤٥٦٧"] {
            XCTAssertThrowsError(try PhoneNumberValidator().normalize(input), input)
        }
    }
    func testPastedCodeIsCheckedAsAWhole() throws {
        XCTAssertEqual(try VerificationCodeValidator().validate(" 123456\n"), "123456")
        for value in ["", "12345", "1234567", "12 3456", "a12345", "１２３４５６"] {
            XCTAssertThrowsError(try VerificationCodeValidator().validate(value), value)
        }
    }
    func testNameValidationChecksMoreThanTheLastPastedCharacter() throws {
        var value = draft()
        for name in ["А12Б", "Анна🙂", "Анна\nИванова", "---"] {
            value.name = name
            XCTAssertThrowsError(try validator().validate(value), name)
        }
        for name in ["Анна-Мария Иванова", "O’Connor", "Anne-Marie O'Connor", "José", "Jose\u{301}"] {
            value.name = name
            XCTAssertEqual(try validator().validate(value).name, name)
        }
    }
    func testFutureAndImpossibleBirthDatesAreRejected() throws {
        var value = draft()
        for text in ["24.10.2026", "01.01.2027", "31.02.1990", "29.02.2023", "2020-01-01", "01.01.1990junk", ""] {
            value.birthDateText = text
            XCTAssertThrowsError(try validator().validate(value), text)
        }
    }
    func testBirthdayTodayAndLeapDayAreAccepted() throws {
        var value = draft()
        for text in ["23.10.2026", "29.02.2024"] {
            value.birthDateText = text
            XCTAssertEqual(try validator().validate(value).birthDateText, text)
        }
    }
    func testLegacyBirthYearWindowIsStableAndWriterUsesFourDigits() throws {
        var value = draft()
        value.birthDateText = "01.01.90"
        XCTAssertEqual(try validator().validate(value).birthDateText, "01.01.1990")
        value.birthDateText = "01.01.20"
        XCTAssertEqual(try validator().validate(value).birthDateText, "01.01.2020")
    }
    func testAppUsesGregorianDateComponentsRegardlessOfDeviceCalendarChoice() {
        XCTAssertEqual(AppCalendar.current.identifier, .gregorian)
        XCTAssertEqual(AppCalendar.current.firstWeekday, 2)
    }
    func testNonexistentDayInTimeZoneDoesNotSilentlyMoveToNextDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Pacific/Apia"))
        let skipped = try TrainingDay(year: 2011, month: 12, day: 30)
        XCTAssertNil(skipped.date(in: calendar))
    }
    func testTodayIsRecomputedAcrossMidnightAndSelectedContextStaysFixed() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 7 * 3600))
        let evening = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23, minute: 59)))
        let morning = evening.addingTimeInterval(120)
        let selected = TrainingDay(date: evening, calendar: calendar)
        XCTAssertNotEqual(selected, TrainingDay(date: morning, calendar: calendar))
        XCTAssertEqual(LegacyTrainingDate.path(for: selected), ["2026", "12", "62"])
    }
    func testInvalidLegacyDateKeysFailBeforeAnyRequestPathIsUsed() {
        for key in ["", "abc", "-2", "0", "3", "64"] {
            XCTAssertThrowsError(try LegacyTrainingDate.decode(year: "2026", month: "10", doubledDay: key), key)
        }
    }
    func testScreenContextCannotBeReusedByAnotherAccount() throws {
        let owner = SessionUser(id: "owner", phoneNumber: nil)
        let context = try XCTUnwrap(SessionContext(user: owner))
        XCTAssertTrue(context.matches(SessionUser(id: "owner", phoneNumber: "+79991234567")))
        XCTAssertFalse(context.matches(SessionUser(id: "other", phoneNumber: nil)))
        XCTAssertFalse(context.matches(nil))
        XCTAssertNil(SessionContext(user: SessionUser(id: "", phoneNumber: nil)))
    }

    func testExtremeDateComponentsAreRejectedBeforeCalendarConversion() {
        XCTAssertThrowsError(try TrainingDay(year: Int.max, month: 1, day: 1))
        XCTAssertThrowsError(try TrainingDay(year: 0, month: 1, day: 1))
        XCTAssertThrowsError(try TrainingDay(year: 2026, month: Int.max, day: Int.max))
    }

}
