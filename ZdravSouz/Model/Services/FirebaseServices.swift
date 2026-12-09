//
//  FirebaseServices.swift
//  ZdravSouz
//
//  Created by Egor Griva on 28.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation
import Firebase

/// Изолирует одноразовые операции Realtime Database и перенос ответов SDK на главную очередь
private enum FirebaseTransport {
    /// Проверяет компоненты пути и выполняет одноразовое чтение
    /// - Parameters:
    ///   - path: Непустые компоненты без запрещённых Firebase символов
    ///   - completion: Снимок, включая несуществующий, либо ошибка на главной очереди. Отсутствие ответа SDK обрабатывается таймаутом состояния экрана
    static func read(_ path: [String], completion: @escaping (Result<DataSnapshot, Error>) -> Void) {
        guard path.allSatisfy({ !$0.isEmpty && $0.rangeOfCharacter(from: CharacterSet(charactersIn: ".#$[]/")) == nil }) else {
            DispatchQueue.main.async { completion(.failure(AppError.invalidRecord("идентификатор"))) }
            return
        }
        let reference = path.reduce(Database.database().reference()) { $0.child($1) }
        reference.observeSingleEvent(of: .value, with: { snapshot in
            DispatchQueue.main.async { completion(.success(snapshot)) }
        }, withCancel: { error in
            DispatchQueue.main.async { completion(.failure(error)) }
        })
    }

    /// Сериализует непустое JSON-совместимое содержимое снимка
    /// - Parameter snapshot: Снимок существующей записи
    /// - Returns: JSON-данные для LegacyRecordCodec
    /// - Throws: AppError.invalidRecord для null/несовместимого объекта либо ошибка JSONSerialization
    static func data(_ snapshot: DataSnapshot) throws -> Data {
        guard let value = snapshot.value, !(value is NSNull), JSONSerialization.isValidJSONObject(value) else {
            throw AppError.invalidRecord(snapshot.key)
        }
        return try JSONSerialization.data(withJSONObject: value)
    }

    /// Проверяет путь и сообщает об успехе только из подтверждения записи SDK
    /// - Parameters:
    ///   - fields: Поля для записи
    ///   - path: Проверяемые компоненты пути
    ///   - replace: true заменяет запись целиком
    ///   - completion: Подтверждение или ошибка записи на главной очереди
    static func write(_ fields: [String: Any], path: [String], replace: Bool = false,
                      completion: @escaping (Result<Void, Error>) -> Void) {
        guard path.allSatisfy({ !$0.isEmpty && $0.rangeOfCharacter(from: CharacterSet(charactersIn: ".#$[]/")) == nil }) else {
            DispatchQueue.main.async { completion(.failure(AppError.invalidRecord("идентификатор"))) }
            return
        }
        let reference = path.reduce(Database.database().reference()) { $0.child($1) }
        let callback: (Error?, DatabaseReference) -> Void = { error, _ in
            DispatchQueue.main.async {
                if let error = error { completion(.failure(error)) } else { completion(.success(())) }
            }
        }
        if replace { reference.setValue(fields, withCompletionBlock: callback) }
        else { reference.updateChildValues(fields, withCompletionBlock: callback) }
    }
}

/// Адаптер телефонной авторизации Firebase Auth
final class FirebaseAuthenticationService: AuthenticationService {
    /// Представление текущего пользователя Firebase Auth
    var currentUser: SessionUser? {
        Auth.auth().currentUser.map { SessionUser(id: $0.uid, phoneNumber: $0.phoneNumber) }
    }
    /// Запрашивает контекст подтверждения телефона
    /// - Parameters:
    ///   - phoneNumber: Телефон, нормализованный PhoneNumberValidator
    ///   - completion: Однократный результат на главной очереди: контекст SMS либо ошибка валидации или сервиса
    func requestCode(phoneNumber: String, completion: @escaping (Result<PhoneVerification, Error>) -> Void) {
        let normalized: String
        do { normalized = try PhoneNumberValidator().normalize(phoneNumber) }
        catch { DispatchQueue.main.async { completion(.failure(error)) }; return }
        PhoneAuthProvider.provider().verifyPhoneNumber(normalized, uiDelegate: nil) { id, error in
            DispatchQueue.main.async {
                if let error = error { completion(.failure(error)) }
                else if let id = id { completion(.success(PhoneVerification(id: id))) }
                else { completion(.failure(AppError.invalidRecord("verificationID"))) }
            }
        }
    }

    /// Подтверждает SMS-код и устанавливает текущую сессию
    /// - Parameters:
    ///   - verification: Контекст от предшествующего requestCode
    ///   - code: Шесть ASCII-цифр после локальной проверки
    ///   - completion: Однократный результат на главной очереди: авторизованный пользователь либо ошибка
    func signIn(verification: PhoneVerification, code: String, completion: @escaping (Result<SessionUser, Error>) -> Void) {
        let validatedCode: String
        do {
            guard !verification.id.isEmpty else { throw AppError.missingContext }
            validatedCode = try VerificationCodeValidator().validate(code)
        } catch { DispatchQueue.main.async { completion(.failure(error)) }; return }
        let credential = PhoneAuthProvider.provider().credential(withVerificationID: verification.id, verificationCode: validatedCode)
        Auth.auth().signIn(with: credential) { result, error in
            DispatchQueue.main.async {
                if let error = error { completion(.failure(error)) }
                else if let user = result?.user { completion(.success(SessionUser(id: user.uid, phoneNumber: user.phoneNumber))) }
                else { completion(.failure(AppError.signedOut)) }
            }
        }
    }

    /// Синхронно завершает текущую сессию Firebase Auth
    /// - Throws: Ошибка Auth.signOut(), если локальное завершение сессии не удалось
    func signOut() throws { try Auth.auth().signOut() }
}

/// Адаптер профилей с проверкой полей и частичным обновлением
final class FirebaseProfileRepository: ProfileRepository {
    /// Загружает профиль пользователя
    /// - Parameters:
    ///   - userID: Идентификатор владельца профиля
    ///   - completion: Однократный результат на главной очереди: профиль, success(nil) при отсутствии записи или ошибка чтения/формата
    func fetchProfile(userID: String, completion: @escaping (Result<UserProfile?, Error>) -> Void) {
        FirebaseTransport.read(["user", userID]) { result in
            completion(result.flatMap { snapshot in
                Result { snapshot.exists() ? try LegacyRecordCodec.profile(FirebaseTransport.data(snapshot), userID: userID) : nil }
            })
        }
    }

    /// Сохраняет проверенные поля нового профиля
    /// - Parameters:
    ///   - userID: Идентификатор авторизованного владельца
    ///   - draft: Значения формы; репозиторий повторно проверяет их
    ///   - completion: Однократный результат на главной очереди, success означает подтверждённое сохранение, failure сохраняет причину отказа
    func createProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void) {
        save(userID: userID, draft: draft, create: true, completion: completion)
    }

    /// Обновляет редактируемые поля, сохраняя назначение тренера и токен устройства
    /// - Parameters:
    ///   - userID: Идентификатор владельца изменяемого профиля
    ///   - draft: Новые значения формы для проверки
    ///   - completion: Однократный результат на главной очереди после подтверждения записи либо локальной ошибки валидации
    func updateProfile(userID: String, draft: ProfileDraft, completion: @escaping (Result<Void, Error>) -> Void) {
        save(userID: userID, draft: draft, create: false, completion: completion)
    }

    /// Валидирует поля и выполняет частичную запись профиля
    /// - Parameters:
    ///   - userID: Идентификатор владельца
    ///   - draft: Черновик формы
    ///   - create: true добавляет исходное отсутствие назначения тренера
    ///   - completion: Результат валидации синхронно на вызывающей очереди либо подтверждение SDK на главной. Вызывать save на главной очереди
    private func save(userID: String, draft: ProfileDraft, create: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        do {
            let data = try LegacyRecordCodec.profileFields(draft)
            guard var fields = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw AppError.invalidRecord("профиль")
            }
            if create { fields["trener"] = "None" }
            FirebaseTransport.write(fields, path: ["user", userID], completion: completion)
        } catch { completion(.failure(error)) }
    }

    /// Загружает данные назначенного тренера
    /// - Parameters:
    ///   - id: Идентификатор тренера
    ///   - completion: Однократный результат на главной очереди: тренер, success(nil) при отсутствии записи либо ошибка
    func fetchTrainer(id: String, completion: @escaping (Result<Trainer?, Error>) -> Void) {
        FirebaseTransport.read(["treners", id]) { result in
            completion(result.flatMap { snapshot in
                Result { snapshot.exists() ? try LegacyRecordCodec.trainer(FirebaseTransport.data(snapshot), id: id) : nil }
            })
        }
    }

    /// Сохраняет токен регистрации уведомлений у пользователя
    /// - Parameters:
    ///   - userID: Идентификатор пользователя, связанного с устройством
    ///   - token: Токен FCM
    ///   - completion: Однократное подтверждение записи либо ошибка на главной очереди
    func registerDevice(userID: String, token: String, completion: @escaping (Result<Void, Error>) -> Void) {
        FirebaseTransport.write(["fcmid": token], path: ["user", userID], completion: completion)
    }
}

/// Адаптер архивного расписания, скрывающий преобразование дат и объединение справочника
final class FirebaseTrainingRepository: TrainingRepository {
    /// Загружает назначения дня, объединённые со справочником упражнений
    /// - Parameters:
    ///   - userID: Идентификатор пользователя расписания
    ///   - day: Обычный календарный день без архивного преобразования
    ///   - completion: Однократный результат на главной очереди: список по позиции и ID, пустой список при отсутствии назначений либо ошибка
    func fetchSchedule(userID: String, day: TrainingDay, completion: @escaping (Result<[ScheduledExercise], Error>) -> Void) {
        let path = ["trenerovki", userID] + LegacyTrainingDate.path(for: day)
        FirebaseTransport.read(path) { result in
            switch result {
            case .failure(let error): completion(.failure(error))
            case .success(let snapshot):
                do {
                    let records = try snapshot.children.compactMap { $0 as? DataSnapshot }.map {
                        try LegacyRecordCodec.scheduled(FirebaseTransport.data($0), exerciseID: $0.key)
                    }
                    guard !records.isEmpty else { completion(.success([])); return }
                    FirebaseTransport.read(["upraz"]) { catalog in
                        completion(catalog.flatMap { catalog in
                            Result {
                                let needed = Set(records.map { $0.exerciseID })
                                let exercises = try catalog.children.compactMap { $0 as? DataSnapshot }.filter { needed.contains($0.key) }.map {
                                    try LegacyRecordCodec.exercise(FirebaseTransport.data($0), id: $0.key)
                                }
                                return try TrainingListAssembler.assemble(records, exercises: exercises, day: day)
                            }
                        })
                    }
                } catch { completion(.failure(error)) }
            }
        }
    }

    /// Загружает дни, в которых есть назначения
    /// - Parameters:
    ///   - userID: Идентификатор пользователя календаря
    ///   - completion: Однократный результат на главной очереди: уникальные дни по возрастанию, пустой список либо ошибка
    func fetchTrainingDays(userID: String, completion: @escaping (Result<[TrainingDay], Error>) -> Void) {
        FirebaseTransport.read(["trenerovki", userID]) { result in
            completion(result.flatMap { snapshot in
                Result {
                    var days = Set<TrainingDay>()
                    for year in snapshot.children.compactMap({ $0 as? DataSnapshot }) {
                        for month in year.children.compactMap({ $0 as? DataSnapshot }) {
                            for day in month.children.compactMap({ $0 as? DataSnapshot }) {
                                days.insert(try LegacyTrainingDate.decode(year: year.key, month: month.key, doubledDay: day.key))
                            }
                        }
                    }
                    return days.sorted()
                }
            })
        }
    }


    /// Записывает комментарий конкретного назначения
    /// - Parameters:
    ///   - userID: Идентификатор владельца расписания
    ///   - item: Назначение с исходным днём и ID упражнения
    ///   - comment: Непустой комментарий после удаления внешних пробелов контроллером
    ///   - completion: Однократное подтверждение записи либо ошибка на главной очереди. Только success разрешает закрыть экран
    func saveComment(userID: String, item: ScheduledExercise, comment: String, completion: @escaping (Result<Void, Error>) -> Void) {
        FirebaseTransport.write(["comment": comment], path: ["trenerovki", userID] + LegacyTrainingDate.path(for: item.day) + [item.id], completion: completion)
    }
}

/// Загружает изображение из Firebase Storage с пределом 1 МиБ и явной отменой
final class FirebaseExerciseImageRepository: ExerciseImageRepository {
    /// Загружает байты иллюстрации с явной отменой
    /// - Parameters:
    ///   - exerciseID: Идентификатор упражнения, для которого нужна иллюстрация
    ///   - completion: Однократный результат на главной очереди: данные либо ошибка
    /// - Returns: Дескриптор явной отмены
    @discardableResult
    func fetchImage(exerciseID: String, completion: @escaping (Result<Data, Error>) -> Void) -> RequestCancelling {
        let once = SingleCompletion(completion)
        guard !exerciseID.isEmpty, !exerciseID.contains("/") else {
            DispatchQueue.main.async { once.finish(.failure(AppError.invalidRecord("упражнение"))) }
            return AnyRequestCancellation { once.finish(.failure(AppError.cancelled)) }
        }
        let task = Storage.storage().reference().child("\(exerciseID).jpg").getData(maxSize: 1024 * 1024) { data, error in
            if let error = error { once.finish(.failure(error)) }
            else if let data = data { once.finish(.success(data)) }
            else { once.finish(.failure(AppError.invalidRecord("изображение"))) }
        }
        return AnyRequestCancellation { once.finish(.failure(AppError.cancelled)); task.cancel() }
    }
}
