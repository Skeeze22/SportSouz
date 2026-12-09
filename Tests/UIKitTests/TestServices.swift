//
//  TestServices.swift
//  ZdravSouzTests
//
//  Created by Egor Griva on 20.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit
@testable import ZdravSouz

/// Фикстуры только для XCTest-target; в исходники приложения не входят
/// Ошибки и незавершающиеся запросы задаёт UIAuditBackend в регрессионных тестах
final class TestBackend: AuthenticationService, ProfileRepository, TrainingRepository, ExerciseImageRepository {
    /// Авторизованный пользователь фикстуры; nil после вызова signOut().
    private(set) var currentUser: SessionUser?
    /// Профили, которые могут изменяться в течение одного теста.
    private var profiles: [String: UserProfile] = [:]
    /// Назначения пользователя по обычным календарным дням.
    private var schedule: [TrainingDay: [ScheduledExercise]] = [:]
    /// Единственное упражнение базового набора данных.
    private let exercise = Exercise(id: "walking", name: "Ходьба", details: "Пройдите в спокойном темпе 10 минут.")

    /// Создаёт заполненный профиль и назначения на сегодня и вчера.
    ///
    /// - Parameter signedIn: Нужно ли сразу создать сессию фиктивного пользователя.
    init(signedIn: Bool = true) {
        let user = SessionUser(id: "test-user", phoneNumber: "+70000000000")
        currentUser = signedIn ? user : nil
        profiles[user.id] = UserProfile(userID: user.id, name: "Анна Примерова", birthDateText: "01.01.1990",
                                       email: "anna@example.com", gender: .female, health: "Без ограничений", trainerID: "test-trainer")
        let today = TrainingDay(date: Date())
        schedule[today] = [ScheduledExercise(day: today, exercise: exercise, assignment: "10 минут", comment: nil, position: 1)]
        if let yesterday = AppCalendar.current.date(byAdding: .day, value: -1, to: Date()) {
            let day = TrainingDay(date: yesterday)
            schedule[day] = [ScheduledExercise(day: day, exercise: exercise, assignment: "10 минут", comment: "Выполнено", position: 1)]
        }
    }

    /// Планирует результат фикстуры на главной очереди.
    ///
    /// - Parameters:
    ///   - value: Значение или ошибка операции.
    ///   - completion: Получатель результата.
    private func complete<T>(_ value: Result<T, Error>, _ completion: @escaping (Result<T, Error>) -> Void) {
        DispatchQueue.main.async { completion(value) }
    }

    /// Возвращает контекст подтверждения без отправки SMS.
    ///
    /// - Parameters:
    ///   - phoneNumber: Номер из проверяемого экрана; фикстура его не использует.
    ///   - completion: Получает контекст test-verification на главной очереди.
    func requestCode(phoneNumber: String, completion: @escaping (Result<PhoneVerification, Error>) -> Void) {
        complete(.success(PhoneVerification(id: "test-verification")), completion)
    }

    /// Принимает только контекст фикстуры и код 123456.
    ///
    /// - Parameters:
    ///   - verification: Контекст от requestCode.
    ///   - code: Проверяемый код.
    ///   - completion: Пользователь фикстуры либо ошибка на главной очереди.
    func signIn(verification: PhoneVerification, code: String, completion: @escaping (Result<SessionUser, Error>) -> Void) {
        guard verification.id == "test-verification", code == "123456" else {
            complete(.failure(AppError.missingContext), completion)
            return
        }
        let user = SessionUser(id: "test-user", phoneNumber: "+70000000000")
        currentUser = user
        complete(.success(user), completion)
    }

    /// Очищает сессию фикстуры синхронно, не обращаясь к Firebase.
    func signOut() throws { currentUser = nil }

    /// Читает профиль из состояния текущего теста.
    ///
    /// - Parameters:
    ///   - userID: Идентификатор владельца.
    ///   - completion: Профиль либо nil на главной очереди.
    func fetchProfile(userID: String, completion: @escaping (Result<UserProfile?, Error>) -> Void) {
        complete(.success(profiles[userID]), completion)
    }

    /// Проверяет и сохраняет профиль только в памяти теста.
    ///
    /// - Parameters:
    ///   - userID: Идентификатор владельца.
    ///   - draft: Поля формы для проверки.
    ///   - completion: Подтверждение или ошибка валидации на главной очереди.
    func createProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void) {
        do {
            let value = try ProfileValidator().validate(draft)
            profiles[userID] = UserProfile(userID: userID, name: value.name, birthDateText: value.birthDateText,
                                          email: value.email, gender: value.gender, health: value.health,
                                          trainerID: profiles[userID]?.trainerID)
            complete(.success(()), completion)
        } catch { complete(.failure(error), completion) }
    }

    /// Обновляет профиль через ту же проверку, сохраняя назначение тренера.
    ///
    /// - Parameters:
    ///   - userID: Владелец изменяемого профиля.
    ///   - draft: Новые значения формы.
    ///   - completion: Результат обновления на главной очереди.
    func updateProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void) {
        createProfile(userID: userID, draft: draft, completion: completion)
    }

    /// Возвращает фиксированное имя тренера.
    ///
    /// - Parameters:
    ///   - id: Идентификатор, который будет скопирован в результат.
    ///   - completion: Тренер фикстуры на главной очереди.
    func fetchTrainer(id: String, completion: @escaping (Result<Trainer?, Error>) -> Void) {
        complete(.success(Trainer(id: id, firstName: "Иван", lastName: "Тренеров")), completion)
    }

    /// Подтверждает операцию, не регистрируя устройство.
    ///
    /// - Parameters:
    ///   - userID: Владелец; значение не используется.
    ///   - token: Токен; значение не сохраняется.
    ///   - completion: Успех на главной очереди.
    func registerDevice(userID: String, token: String, completion: @escaping (Result<Void, Error>) -> Void) {
        complete(.success(()), completion)
    }

    /// Возвращает назначения выбранного дня.
    ///
    /// - Parameters:
    ///   - userID: Владелец; набор данных содержит одного пользователя.
    ///   - day: Обычный календарный день.
    ///   - completion: Список либо пустой массив на главной очереди.
    func fetchSchedule(userID: String, day: TrainingDay, completion: @escaping (Result<[ScheduledExercise], Error>) -> Void) {
        complete(.success(schedule[day] ?? []), completion)
    }

    /// Возвращает отсортированные дни назначений фикстуры.
    ///
    /// - Parameters:
    ///   - userID: Владелец; набор данных содержит одного пользователя.
    ///   - completion: Список дней на главной очереди.
    func fetchTrainingDays(userID: String, completion: @escaping (Result<[TrainingDay], Error>) -> Void) {
        complete(.success(schedule.keys.sorted()), completion)
    }


    /// Изменяет комментарий существующего назначения в памяти.
    ///
    /// - Parameters:
    ///   - userID: Владелец; набор данных содержит одного пользователя.
    ///   - item: Исходное назначение с датой и ID.
    ///   - comment: Новый комментарий.
    ///   - completion: Подтверждение либо missingContext на главной очереди.
    func saveComment(userID: String, item: ScheduledExercise, comment: String, completion: @escaping (Result<Void, Error>) -> Void) {
        guard var items = schedule[item.day], let index = items.firstIndex(where: { $0.id == item.id }) else {
            complete(.failure(AppError.missingContext), completion)
            return
        }
        items[index].comment = comment
        schedule[item.day] = items
        complete(.success(()), completion)
    }

    /// Возвращает локальное изображение для проверки экрана без сети.
    ///
    /// - Parameters:
    ///   - exerciseID: Идентификатор; фикстура использует один ресурс для всех упражнений.
    ///   - completion: PNG, ошибка отсутствующего ресурса или отмена на главной очереди.
    /// - Returns: Дескриптор явной отмены с однократным завершением.
    @discardableResult
    func fetchImage(exerciseID: String, completion: @escaping (Result<Data, Error>) -> Void) -> RequestCancelling {
        let once = SingleCompletion(completion)
        DispatchQueue.main.async {
            guard let data = UIImage(named: "image 1")?.pngData() else {
                once.finish(.failure(AppError.invalidRecord("изображение")))
                return
            }
            once.finish(.success(data))
        }
        return AnyRequestCancellation { once.finish(.failure(AppError.cancelled)) }
    }
}

/// Заглушка системных разрешений, доступная только автотестам.
final class TestNotifications: NotificationManaging {
    /// Синхронно подтверждает разрешение без системного диалога.
    /// - Parameter completion: Получает true.
    func requestPermissionIfNeeded(completion: @escaping (Bool) -> Void) { completion(true) }
    /// Принимает смену пользователя без регистрации устройства.
    /// - Parameter userID: Идентификатор или nil; значение не используется.
    func associateDevice(with userID: String?) {}
}

/// Не открывает браузер при проверке контроллеров.
private struct TestLinks: ExternalLinkOpening {
    /// Принимает действие без внешнего эффекта.
    /// - Parameter destination: Направление, выбранное проверяемым экраном.
    func open(_ destination: ExternalDestination) {}
}

extension AppServices {
    /// Собирает фикстуры через явное внедрение зависимостей в XCTest.
    /// - Returns: Сервисы, отсутствующие в основном target и недоступные при обычном запуске приложения.
    static func testing() -> AppServices {
        let backend = TestBackend()
        return AppServices(authentication: backend, profiles: backend, trainings: backend,
                           images: CachedImageRepository(upstream: backend, validate: { UIImage(data: $0) != nil }),
                           notifications: TestNotifications(), links: TestLinks())
    }
}
