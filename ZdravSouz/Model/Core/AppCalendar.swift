//
//  AppCalendar.swift
//  ZdravSouz
//
//  Created by Egor Griva on 09.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Общий календарь для дат приложения, независимый от выбранной пользователем календарной системы
enum AppCalendar {
    /// Григорианский календарь с русской локалью, понедельником в начале недели и текущим часовым поясом устройства
    static var current: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.locale = Locale(identifier: "ru_RU")
        value.timeZone = .autoupdatingCurrent
        value.firstWeekday = 2
        return value
    }
}

/// Преобразует текст даты рождения без неявного выбора столетия
struct BirthDateCodec {
    /// Распознаёт дд.мм.гггг и архивный дд.мм.гг
    /// - Parameters:
    ///   - text: Текст только с ASCII-цифрами и точками, без внешних пробелов
    ///   - calendar: Календарь и часовой пояс результата
    /// - Returns: Существующая дата либо nil при неверном формате или компонентах
    static func parse(_ text: String, calendar: Calendar = AppCalendar.current) -> Date? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 2, parts[1].count == 2,
              parts[2].count == 4 || parts[2].count == 2,
              parts.allSatisfy({ $0.unicodeScalars.allSatisfy { (48...57).contains($0.value) } }),
              let day = Int(parts[0]), let month = Int(parts[1]), var year = Int(parts[2]) else { return nil }
        // Новые значения имеют четырёхзначный год без зависящего от локали выбора столетия
        if parts[2].count == 2 { year += year >= 40 ? 1900 : 2000 }
        guard let value = try? TrainingDay(year: year, month: month, day: day) else { return nil }
        return value.date(in: calendar)
    }
    /// Форматирует дату рождения с ведущими нулями и четырёхзначным годом
    /// - Parameters:
    ///   - date: Дата для отображения
    ///   - calendar: Календарь, в котором выделяется день
    /// - Returns: Строка дд.мм.гггг
    static func format(_ date: Date, calendar: Calendar = AppCalendar.current) -> String {
        let day = TrainingDay(date: date, calendar: calendar)
        return String(format: "%02d.%02d.%04d", day.day, day.month, day.year)
    }
}

/// Нормализует российские национальные номера и международные номера с явным знаком +
struct PhoneNumberValidator {
    /// Удаляет допустимые разделители и приводит номер к форме с +
    /// Десять цифр и российские префиксы 7/8 преобразуются в +7; международный номер должен содержать 8…15 цифр, первая из которых не ноль
    /// - Parameter input: Номер из поля ввода, допустимы пробелы, неразрывные пробелы, круглые скобки и дефисы
    /// - Returns: Нормализованный номер для сервиса авторизации
    /// - Throws: InputValidationError.phone при недопустимом символе, длине или префиксе
    func normalize(_ input: String) throws -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet(charactersIn: "+0123456789 ()-\u{00a0}")
        guard trimmed.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { throw InputValidationError.phone }
        let compact = trimmed.filter { !" ()-\u{00a0}".contains($0) }
        let value: String
        if compact.hasPrefix("+") { value = compact }
        else if compact.count == 11 && compact.hasPrefix("8") { value = "+7" + compact.dropFirst() }
        else if compact.count == 11 && compact.hasPrefix("7") { value = "+" + compact }
        else if compact.count == 10 { value = "+7" + compact }
        else { throw InputValidationError.phone }
        let digits = value.dropFirst()
        guard (8...15).contains(digits.count), digits.first != "0",
              digits.unicodeScalars.allSatisfy({ (48...57).contains($0.value) }) else { throw InputValidationError.phone }
        if value.hasPrefix("+7"), digits.count != 11 { throw InputValidationError.phone }
        return value
    }
}

/// Проверяет локальный формат SMS-кода до обращения к сервису авторизации
struct VerificationCodeValidator {
    /// Удаляет внешние пробелы и проверяет наличие ровно шести ASCII-цифр
    /// - Parameter input: Введённый SMS-код
    /// - Returns: Очищенный шестизначный код
    /// - Throws: InputValidationError.code при неверной длине или наличии других символов
    func validate(_ input: String) throws -> String {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.count == 6, value.unicodeScalars.allSatisfy({ (48...57).contains($0.value) }) else {
            throw InputValidationError.code
        }
        return value
    }
}

/// Ошибки локального ввода телефона, SMS-кода и комментария
enum InputValidationError: LocalizedError {
    case phone, code, comment
    /// Локализованная подсказка, объясняющая, что исправить во введённом значении
    var errorDescription: String? {
        switch self {
        case .phone: return L10n.text("Введите корректный телефон: +7…, 8… или международный номер с +")
        case .code: return L10n.text("Введите шесть цифр кода подтверждения")
        case .comment: return L10n.text("Введите комментарий")
        }
    }
}
