//
//  LegacyRecordCodec.swift
//  ZdravSouz
//
//  Created by Egor Griva on 28.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Преобразует архивные JSON-записи в типы приложения
struct LegacyRecordCodec {
    /// Декодирует запись профиля и передаёт идентификатор из контекста запроса
    /// - Parameters:
    ///   - data: JSON-данные одной записи
    ///   - userID: Идентификатор, полученный отдельно от содержимого записи
    /// - Returns: Профиль, отсутствующие обязательные для формы строки пока остаются пустыми, чтобы пользователь мог их дополнить
    /// - Throws: AppError.invalidRecord при несовместимом формате или типе поля
    static func profile(_ data: Data, userID: String) throws -> UserProfile {
        let record = try decode(ProfileRecord.self, from: data, field: L10n.text("профиль"))
        return UserProfile(userID: userID, name: record.name, birthDateText: record.date,
                           email: record.mail, gender: record.gender, health: record.health,
                           trainerID: optionalLegacyValue(record.trener))
    }

    /// Декодирует запись упражнения и передаёт идентификатор из контекста запроса
    /// - Parameters:
    ///   - data: JSON-данные одной записи
    ///   - id: Идентификатор, полученный отдельно от содержимого записи
    /// - Returns: Упражнение с обязательными строковыми названием и инструкцией
    /// - Throws: AppError.invalidRecord при несовместимом формате или типе поля
    static func exercise(_ data: Data, id: String) throws -> Exercise {
        let record = try decode(ExerciseRecord.self, from: data, field: L10n.text("упражнение"))
        return Exercise(id: id, name: record.name, details: record.info)
    }

    /// Декодирует запись назначения и передаёт идентификатор из контекста запроса
    /// - Parameters:
    ///   - data: JSON-данные одной записи
    ///   - exerciseID: Идентификатор, полученный отдельно от содержимого записи
    /// - Returns: Назначение с положительной позицией и нормализованным необязательным комментарием
    /// - Throws: AppError.invalidRecord при несовместимом формате или типе поля
    static func scheduled(_ data: Data, exerciseID: String) throws -> ScheduledExerciseRecord {
        let record = try decode(ScheduleRecord.self, from: data, field: L10n.text("назначенная тренировка"))
        return ScheduledExerciseRecord(exerciseID: exerciseID, assignment: record.info,
                                       comment: optionalLegacyValue(record.comment), position: record.position.value)
    }

    /// Декодирует запись тренера и передаёт идентификатор из контекста запроса
    /// - Parameters:
    ///   - data: JSON-данные одной записи
    ///   - id: Идентификатор, полученный отдельно от содержимого записи
    /// - Returns: Тренер; отсутствующие части имени представлены пустыми строками
    /// - Throws: AppError.invalidRecord при несовместимом формате или типе поля
    static func trainer(_ data: Data, id: String) throws -> Trainer {
        let record = try decode(TrainerRecord.self, from: data, field: L10n.text("тренер"))
        return Trainer(id: id, firstName: record.first_name, lastName: record.last_name)
    }

    /// Проверяет черновик и кодирует только редактируемые поля.
    /// Назначение тренера и регистрационный токен устройства не входят в результат, чтобы редактирование их не перезаписывало
    /// - Parameter draft: Черновик, который будет повторно проверен ProfileValidator
    /// - Returns: JSON-объект с редактируемыми полями
    /// - Throws: ProfileValidationError при неверном вводе либо ошибка JSONEncoder
    static func profileFields(_ draft: ProfileDraft) throws -> Data {
        let draft = try ProfileValidator().validate(draft)
        return try JSONEncoder().encode(ProfileFields(name: draft.name, date: draft.birthDateText,
                                                       mail: draft.email, gender: draft.gender, health: draft.health))
    }
    /// Удаляет пробелы по краям и нормализует архивный маркер отсутствия значения
    /// - Parameter value: Исходная необязательная строка
    /// - Returns: Непустая строка либо nil для отсутствия, пустоты, пробелов и точного маркера None
    private static func optionalLegacyValue(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), value != "None", !value.isEmpty else { return nil }
        return value
    }

    /// Декодирует DTO, заменяя внутреннюю ошибку декодера понятной ошибкой поля
    /// - Parameters:
    ///   - type: Тип промежуточной записи
    ///   - data: JSON-данные для декодирования
    ///   - field: Название записи для сообщения пользователю
    /// - Returns: Значение запрошенного тип
    /// - Throws: AppError.invalidRecord при любой ошибке JSONDecoder
    private static func decode<T: Decodable>(_ type: T.Type, from data: Data, field: String) throws -> T {
        do { return try JSONDecoder().decode(type, from: data) }
        catch { throw AppError.invalidRecord(field) }
    }

    /// Промежуточная запись чтения профиля; допускает неполные исторические данные.
    private struct ProfileRecord: Decodable {
        /// Имя пользователя
        let name: String
        /// Текст даты рождения
        let date: String
        /// Адрес электронной почты
        let mail: String
        /// Выбранный пол
        let gender: Gender?
        /// Сведения о здоровье.
        let health: String
        /// Архивная необязательная ссылка на тренера до нормализации маркера
        let trener: String?
        /// Сопоставляет имена полей DTO с архивной записью
        private enum CodingKeys: String, CodingKey { case name, date, mail, gender, health, trener }
        /// Читает поля профиля, заменяя отсутствующие строки пустыми и неизвестный пол на nil
        /// - Parameter decoder: Декодер текущего JSON-объекта
        /// - Throws: Ошибка DecodingError при несовместимом типе присутствующего поля
        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
            date = try values.decodeIfPresent(String.self, forKey: .date) ?? ""
            mail = try values.decodeIfPresent(String.self, forKey: .mail) ?? ""
            health = try values.decodeIfPresent(String.self, forKey: .health) ?? ""
            trener = try values.decodeIfPresent(String.self, forKey: .trener)
            gender = try values.decodeIfPresent(String.self, forKey: .gender).flatMap(Gender.init(rawValue:))
        }
    }
    /// Промежуточная запись только редактируемых полей профиля для JSONEncoder
    private struct ProfileFields: Encodable {
        /// Имя пользователя
        let name: String
        /// Текст даты рождения
        let date: String
        /// Адрес электронной почты
        let mail: String
        /// Выбранный пол; nil для отсутствующего значения
        let gender: Gender?
        /// Сведения о здоровье
        let health: String
    }
    /// Промежуточная запись названия и инструкции упражнения
    private struct ExerciseRecord: Decodable {
        /// Название упражнения
        let name: String;
        /// Полный текст инструкции
        let info: String
    }
    /// Промежуточная запись задания, комментария и позиции
    private struct ScheduleRecord: Decodable {
        /// Назначенное задание
        let info: String;
        /// Исходный необязательный комментарий до нормализации
        let comment: String?;
        /// Проверенное положительное значение порядка
        let position: Position
    }
    /// Промежуточная запись имени тренера с поддержкой отсутствующих частей
    private struct TrainerRecord: Decodable {
        /// Имя тренера
        let first_name: String
        /// Фамилия тренера
        let last_name: String
        /// Сопоставляет имена полей DTO с архивной записью
        private enum CodingKeys: String, CodingKey { case first_name, last_name }
        /// Читает имя и фамилию, допускает отсутствие каждой части
        /// - Parameter decoder: Декодер записи тренера
        /// - Throws: Ошибка DecodingError, если присутствующее значение не является строкой
        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            first_name = try values.decodeIfPresent(String.self, forKey: .first_name) ?? ""
            last_name = try values.decodeIfPresent(String.self, forKey: .last_name) ?? ""
        }
    }
    /// Положительная позиция, принимаемая как JSON-число или строковое целое
    private struct Position: Decodable {
        /// Положительное целое значение позиции
        let value: Int
        /// Принимает целое число или строковое целое и проверяет положительность
        /// - Parameter decoder: Декодер одиночного значения позици
        /// - Throws: DecodingError для несовместимого типа или AppError.invalidRecord для неположительного/нечислового значения
        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Int.self) { value = number }
            else if let number = Int(try container.decode(String.self)) { value = number }
            else { throw AppError.invalidRecord("position") }
            guard value > 0 else { throw AppError.invalidRecord("position") }
        }
    }
}
