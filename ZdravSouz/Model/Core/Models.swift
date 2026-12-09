//
//  Models.swift
//  ZdravSouz
//
//  Created by Egor Griva on 24.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Ошибки сессии, загрузки и проверки записей, пригодные для показа пользователю
enum AppError: LocalizedError {
    case signedOut, missingContext, timedOut, cancelled, invalidRecord(String), missingExercise(String)
    /// Локализованное описание причины ошибки для интерфейса
    var errorDescription: String? {
        switch self {
        case .signedOut: return L10n.text("Сессия завершена. Войдите снова.")
        case .missingContext: return L10n.text("Не удалось определить данные экрана.")
        case .timedOut: return L10n.text("Сервер не ответил вовремя. Проверьте соединение и повторите попытку.")
        case .cancelled: return L10n.text("Загрузка отменена.")
        case .invalidRecord(let field): return L10n.format("Некорректные данные: %@.", L10n.text(field))
        case .missingExercise(let id): return L10n.format("Упражнение %@ отсутствует в справочнике.", id)
        }
    }
}

/// Идентификатор и телефон пользователя текущей сессии без зависимости от SDK авторизации
struct SessionUser: Equatable {
    /// Уникальный идентификатор пользователя авторизации
    let id: String
    /// Подтверждённый телефон; nil, если сервис его не предоставил
    let phoneNumber: String?
}

/// Снимок идентификатора пользователя для отбрасывания результатов после смены аккаунта
struct SessionContext: Equatable {
    /// Идентификатор пользователя на момент создания контекста
    let userID: String
    /// Сохраняет идентификатор существующей непустой сессии
    /// - Parameter user: Пользователь, с которым начинается операция
    /// - Returns: Контекст сессии либо nil при отсутствии пользователя или пустом идентификаторе
    init?(user: SessionUser?) {
        guard let id = user?.id, !id.isEmpty else { return nil }
        userID = id
    }
    /// Проверяет, относится ли текущая сессия к исходному пользователю
    /// - Parameter user: Пользователь после завершения асинхронной операции
    /// - Returns: true при совпадении идентификаторов; false после выхода или смены пользователя
    func matches(_ user: SessionUser?) -> Bool { userID == user?.id }
}

/// Контекст подтверждения телефона, полученный после запроса SMS
struct PhoneVerification: Equatable {
    /// Непустой идентификатор запроса SMS, необходимый для последующего входа
    let id: String
}
/// Выбор пола; строковые значения сохранены для совместимости архивного приложения
enum Gender: String, Codable {
    case male = "Мужчина"
    case female = "Женщина"
}
/// Профиль пользователя, который контроллер получает от фаербейза
struct UserProfile: Equatable {
    /// Идентификатор владельца профиля
    let userID: String
    /// Имя пользователя для отображения и редактирования
    var name: String
    /// Текст даты рождения; при редактировании сохраняется до нормализации валидатором
    var birthDateText: String
    /// Адрес электронной почты
    var email: String
    /// Пол пользователя; nil означает, что значение ещё не выбрано или не распознано
    var gender: Gender?
    /// Введённые пользователем сведения о здоровье
    var health: String
    /// Идентификатор назначенного тренера; nil означает отсутствие назначения
    var trainerID: String?
}

/// Редактируемые поля профиля до проверки и сохранения
struct ProfileDraft: Equatable {
    /// Редактируемое имя; проверка удаляет пробелы по краям
    var name = ""
    /// Дата рождения, введённая в поле формы
    var birthDateText = ""
    /// Адрес электронной почты до проверки формата
    var email = ""
    /// Выбранный пол; nil до выбора
    var gender: Gender?
    /// Редактируемое описание здоровья; обязательно для сохранения
    var health = ""

    /// Создаёт пустой черновик для регистрации
    init() {}

    /// Копирует редактируемые поля, не включая назначенного тренера и идентификатор пользователя
    /// - Parameter profile: Загруженный профиль для редактирования
    init(profile: UserProfile) {
        name = profile.name
        birthDateText = profile.birthDateText
        email = profile.email
        gender = profile.gender
        health = profile.health
    }
}

/// Проверяет обязательные поля, имя, дату рождения, пол и адрес электронной почты
struct ProfileValidator {
    /// Источник текущей даты; подменяется в тестах для проверки границы даты рождения
    var now: () -> Date = Date.init
    /// Удаляет внешние пробелы и проверяет поля формы.
    /// Имя допускает буквы, комбинируемые знаки, пробелы, дефисы и апострофы. Дата рождения должна существовать и быть не позже сегодняшней
    /// - Parameter draft: Непроверенные значения всех редактируемых полей
    /// - Returns: Нормализованный черновик с четырёхзначным годом
    /// - Throws: ProfileValidationError для первого нарушенного правила
    func validate(_ draft: ProfileDraft) throws -> ProfileDraft {
        var result = draft
        result.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        result.birthDateText = draft.birthDateText.trimmingCharacters(in: .whitespacesAndNewlines)
        result.email = draft.email.trimmingCharacters(in: .whitespacesAndNewlines)
        result.health = draft.health.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.name.isEmpty, !result.birthDateText.isEmpty,
              !result.email.isEmpty, !result.health.isEmpty else {
            throw ProfileValidationError.requiredFields
        }
        let letters = CharacterSet.letters.union(.nonBaseCharacters)
        let separators = CharacterSet(charactersIn: " -'’")
        guard result.name.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) }),
              result.name.unicodeScalars.allSatisfy({ letters.contains($0) || separators.contains($0) }) else {
            throw ProfileValidationError.name
        }
        guard let birthDate = BirthDateCodec.parse(result.birthDateText),
              birthDate <= AppCalendar.current.startOfDay(for: now()) else { throw ProfileValidationError.birthDate }
        result.birthDateText = BirthDateCodec.format(birthDate)
        guard result.gender != nil else { throw ProfileValidationError.gender }
        let expression = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        guard result.email.range(of: "^" + expression + "$", options: .regularExpression) != nil else {
            throw ProfileValidationError.email
        }
        return result
    }
}

/// Причина отклонения формы профиля с локализованным пояснением
enum ProfileValidationError: LocalizedError {
    case requiredFields, gender, email, name, birthDate
    /// Локализованное описание причины ошибки для интерфейса
    var errorDescription: String? {
        switch self {
        case .requiredFields: return L10n.text("Все поля должны быть заполнены")
        case .gender: return L10n.text("Выберите пол")
        case .email: return L10n.text("Email введён некорректно")
        case .name: return L10n.text("Имя может содержать буквы, пробелы, дефисы и апострофы")
        case .birthDate: return L10n.text("Введите существующую дату рождения не позже сегодняшней: дд.мм.гггг")
        }
    }
}

/// Календарный день без времени суток; сравнивается по году, месяцу и числу
struct TrainingDay: Hashable, Comparable {
    /// Год григорианского календаря
    let year: Int
    /// Месяц от 1 до 12
    let month: Int
    /// Число месяца, проверенное при создании из компонентов
    let day: Int
    /// Выделяет календарный день из момента времени
    /// - Parameters:
    ///   - date: Исходный момент времени
    ///   - calendar: Календарь и часовой пояс для определения локального дня
    init(date: Date, calendar: Calendar = AppCalendar.current) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        year = components.year ?? 1970
        month = components.month ?? 1
        day = components.day ?? 1
    }
    /// Создаёт существующий григорианский день без автоматического переноса некорректных компонентов
    /// - Parameters:
    ///   - year: Год от 1 до 9999
    ///   - month: Месяц от 1 до 12
    ///   - day: Число, допустимое в указанном месяце
    /// - Throws: AppError.invalidRecord, если компоненты не образуют существующую дату
    init(year: Int, month: Int, day: Int) throws {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else {
            throw AppError.invalidRecord(L10n.text("дата"))
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let parts = DateComponents(year: year, month: month, day: day)
        guard let date = calendar.date(from: parts),
              calendar.dateComponents([.year, .month, .day], from: date) == parts else {
            throw AppError.invalidRecord(L10n.text("дата"))
        }
        self.year = year
        self.month = month
        self.day = day
    }
    /// Преобразует день в дату в указанном календаре с проверкой обратного преобразования
    /// - Parameter calendar: Календарь и часовой пояс результата
    /// - Returns: Дата либо nil, если календарь не может представить компоненты без изменения
    func date(in calendar: Calendar = AppCalendar.current) -> Date? {
        let parts = DateComponents(year: year, month: month, day: day)
        guard let value = calendar.date(from: parts),
              calendar.dateComponents([.year, .month, .day], from: value) == parts else { return nil }
        return value
    }

    /// Сравнивает дни в хронологическом порядке без преобразования в UTC
    /// - Parameters:
    ///   - lhs: День слева от оператора
    ///   - rhs: День справа от оператора
    /// - Returns: true, если lhs предшествует rhs
    static func < (lhs: TrainingDay, rhs: TrainingDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

/// Преобразует обычный день в архивный ключ даты и обратно
/// Удвоение дня сохранено ради совместимости; исходная причина этого правила неизвестна
struct LegacyTrainingDate {
    /// Кодирует компоненты дня для совместимого обращения к архивному хранилищу
    /// - Parameter date: Обычный календарный день приложения
    /// - Returns: Строковые год, месяц и удвоенное число дня в порядке следования пути
    static func path(for date: TrainingDay) -> [String] {
        [String(date.year), String(date.month), String(date.day * 2)]
    }
    /// Восстанавливает день из архивных строковых компонентов
    /// - Parameters:
    ///   - year: Строковый год
    ///   - month: Строковый месяц
    ///   - doubledDay: Чётный ключ, равный удвоенному числу дня
    /// - Returns: Проверенный календарный день
    /// - Throws: AppError.invalidRecord при нечисловом, нечётном или несуществующем значении даты
    static func decode(year: String, month: String, doubledDay: String) throws -> TrainingDay {
        guard let year = Int(year), let month = Int(month), let key = Int(doubledDay), key % 2 == 0 else {
            throw AppError.invalidRecord(L10n.text("ключ даты"))
        }
        return try TrainingDay(year: year, month: month, day: key / 2)
    }
}

/// Название и инструкция упражнения из справочника
struct Exercise: Equatable {
    /// Идентификатор упражнения в справочнике
    let id: String
    /// Название упражнения
    let name: String
    /// Текст инструкции к упражнению
    let details: String
}

/// Назначение упражнения до объединения со справочником
struct ScheduledExerciseRecord: Equatable {
    /// Идентификатор упражнения для объединения со справочником
    let exerciseID: String
    /// Назначенное задание на день
    let assignment: String
    /// Нормализованный комментарий; nil означает отсутствие отметки о выполнении
    let comment: String?
    /// Порядок упражнения в списке; архивный декодер требует положительное число
    let position: Int
}

/// Упражнение с назначением, датой, порядком и комментарием о выполнении
struct ScheduledExercise: Equatable {
    /// День, к которому относится назначение
    let day: TrainingDay
    /// Упражнение с названием и инструкцией
    let exercise: Exercise
    /// Задание пользователя на этот день
    let assignment: String
    /// Комментарий о выполнении; кодек преобразует пустые архивные значения в nil
    var comment: String?
    /// Позиция для стабильной сортировки внутри дня
    let position: Int
    /// Идентификатор упражнения, используемый при сохранении комментария
    var id: String { exercise.id }
    /// Признак наличия комментария. Требует предварительной нормализации пустых значений в nil
    var isCompleted: Bool { comment != nil }
}

/// Имя и идентификатор тренера, доступные для отображения
struct Trainer: Equatable {
    /// Идентификатор тренера
    let id: String
    /// Имя тренера, может быть пустым в неполной записи
    let firstName: String
    /// Фамилия тренера, может быть пустой в неполной записи
    let lastName: String
}

/// Объединяет назначения со справочником по идентификаторам и упорядочивает список
struct TrainingListAssembler {
    /// Сопоставляет назначения с упражнениями по ID и сортирует по позиции, затем по ID
    /// При дубликате упражнения в справочнике используется первое значение
    /// - Parameters:
    ///   - records: Назначения на один день
    ///   - exercises: Справочные данные нужных упражнений
    ///   - day: День, который будет записан в каждый элемент результата
    /// - Returns: Упорядоченный список, пустой, если назначений нет
    /// - Throws: AppError.missingExercise, если хотя бы один идентификатор отсутствует в справочнике
    static func assemble(_ records: [ScheduledExerciseRecord], exercises: [Exercise], day: TrainingDay) throws -> [ScheduledExercise] {
        let byID = Dictionary(exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return try records.map { record in
            guard let exercise = byID[record.exerciseID] else { throw AppError.missingExercise(record.exerciseID) }
            return ScheduledExercise(day: day, exercise: exercise, assignment: record.assignment,
                                     comment: record.comment, position: record.position)
        }.sorted { ($0.position, $0.id) < ($1.position, $1.id) }
    }
}

