//
//  ServiceContracts.swift
//  ZdravSouz
//
//  Created by Egor Griva on 24.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Авторизация и текущая сессия.
/// Методы вызываются на главной очереди. Локальная ошибка может завершаться синхронно
protocol AuthenticationService: AnyObject {
    /// Текущий авторизованный пользователь
    var currentUser: SessionUser? { get }
    /// Запрашивает контекст подтверждения телефона
    /// - Parameters:
    ///   - phoneNumber: Телефон, нормализованный PhoneNumberValidator
    ///   - completion: Однократный результат на главной очереди
    func requestCode(phoneNumber: String, completion: @escaping (Result<PhoneVerification, Error>) -> Void)
    /// Подтверждает SMS-код и устанавливает текущую сессию
    /// - Parameters:
    ///   - verification: Контекст от предшествующего requestCode
    ///   - code: Шесть ASCII-цифр после локальной проверки
    ///   - completion: Однократный результат на главной очереди: авторизованный пользователь либо ошибка
    func signIn(verification: PhoneVerification, code: String, completion: @escaping (Result<SessionUser, Error>) -> Void)
    /// Завершает текущую сессию; интерфейс переходит к входу только после успешного возврата
    /// - Throws: Ошибка сервиса авторизации, если завершить сессию не удалось
    func signOut() throws
}
/// Чтение и сохранение профиля и тренера
/// Вызывайте на главной очереди; completion однократный, при локальной валидации может вызываться синхронно. Отсутствие записи и повреждённая запись различаются
protocol ProfileRepository: AnyObject {
    /// Загружает профиль пользователя
    /// - Parameters:
    ///   - userID: Идентификатор владельца профиля
    ///   - completion: Однократный результат на главной очереди: профиль, success(nil) при отсутствии записи или ошибка чтения/формата
    func fetchProfile(userID: String, completion: @escaping (Result<UserProfile?, Error>) -> Void)
    /// Сохраняет проверенные поля нового профиля
    /// - Parameters:
    ///   - userID: Идентификатор авторизованного владельца
    ///   - draft: Значения формы; репозиторий повторно проверяет их
    ///   - completion: Однократный результат на главной очереди; success означает подтверждённое сохранение, failure сохраняет причину отказа
    func createProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void)
    /// Обновляет редактируемые поля, сохраняя назначение тренера и токен устройства
    /// - Parameters:
    ///   - userID: Идентификатор владельца изменяемого профиля
    ///   - draft: Новые значения формы для проверки
    ///   - completion: Однократный результат на главной очереди после подтверждения записи либо локальной ошибки валидации
    func updateProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void)
    /// Загружает данные назначенного тренера
    /// - Parameters:
    ///   - id: Идентификатор тренера
    ///   - completion: Однократный результат на главной очереди: тренер, success(nil) при отсутствии записи либо ошибка
    func fetchTrainer(id: String, completion: @escaping (Result<Trainer?, Error>) -> Void)
    /// Сохраняет токен регистрации уведомлений у пользователя
    /// - Parameters:
    ///   - userID: Идентификатор пользователя, связанного с устройством
    ///   - token: Токен FCM; не путать с бинарным токеном APNs
    ///   - completion: Однократное подтверждение записи либо ошибка на главной очереди
    func registerDevice(userID: String, token: String, completion: @escaping (Result<Void, Error>) -> Void)
}

/// Операции расписания с типизированными днями и упражнениями
/// Вызовы и completion относятся к главной очереди. Таймаут экрана RequestState не является подтверждением отмены серверной операции
protocol TrainingRepository: AnyObject {
    /// Загружает назначения дня, объединённые со справочником упражнений
    /// - Parameters:
    ///   - userID: Идентификатор пользователя расписания
    ///   - day: Обычный календарный день без архивного преобразования
    ///   - completion: Однократный результат на главной очереди: список по позиции и ID, пустой список при отсутствии назначений либо ошибка
    func fetchSchedule(userID: String, day: TrainingDay, completion: @escaping (Result<[ScheduledExercise], Error>) -> Void)
    /// Загружает дни, в которых есть назначения
    /// - Parameters
    ///   - userID: Идентификатор пользователя календаря
    ///   - completion: Однократный результат на главной очереди: уникальные дни по возрастанию, пустой список либо ошибка
    func fetchTrainingDays(userID: String, completion: @escaping (Result<[TrainingDay], Error>) -> Void)

    /// Записывает комментарий конкретного назначения
    /// - Parameters:
    ///   - userID: Идентификатор владельца расписания
    ///   - item: Назначение с исходным днём и ID упражнения
    ///   - comment: Непустой комментарий после удаления внешних пробелов контроллером
    ///   - completion: Однократное подтверждение записи либо ошибка на главной очереди. Только success разрешает закрыть экран
    func saveComment(userID: String, item: ScheduledExercise, comment: String, completion: @escaping (Result<Void, Error>) -> Void)
}
/// Источник изображений с однократным результатом и дескриптором отмены
/// Вызывать на главной очереди. Проверка возможности декодирования изображения выполняется кэшем или экраном инструкции
protocol ExerciseImageRepository: AnyObject {
    /// Загружает байты иллюстрации с явной отменой
    /// - Parameters:
    ///   - exerciseID: Идентификатор упражнения, для которого нужна иллюстрация
    ///   - completion: Однократный результат на главной очереди
    /// - Returns: Дескриптор явной отмены; освобождение без cancel() не отменяет запрос
    @discardableResult
    func fetchImage(exerciseID: String, completion: @escaping (Result<Data, Error>) -> Void) -> RequestCancelling
}
