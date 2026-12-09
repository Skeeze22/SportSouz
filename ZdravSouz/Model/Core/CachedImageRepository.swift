//
//  CachedImageRepository.swift
//  ZdravSouz
//
//  Created by Egor Griva on 16.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Кэширует проверенные изображения только в памяти
final class CachedImageRepository: ExerciseImageRepository {
    /// Байты изображения вместе с абсолютным сроком годности кэша
    private final class Entry: NSObject {
        /// Проверенные байты изображения
        let data: Data
        /// Момент, после которого запись считается просроченной
        let expiresAt: Date
        /// Создаёт запись, не продлевающую срок жизни при чтении
        /// - Parameters:
        ///   - data: Байты изображения
        ///   - expiresAt: Абсолютное время истечения записи
        init(data: Data, expiresAt: Date) { self.data = data; self.expiresAt = expiresAt }
    }
    /// Источник изображений при промахе кэша
    private let upstream: ExerciseImageRepository
    /// Проверяет возможность декодирования успешного ответа
    private let validate: (Data) -> Bool
    /// Источник времени для TTl
    private let now: () -> Date
    /// Потокобезопасное хранилище с автоматическим вытеснением
    private let cache = NSCache<NSString, Entry>()

    /// Создаёт кэш над заданным источником, не выполняя загрузку.
    /// - Parameters:
    ///   - upstream: Репозиторий, соблюдающий контракт ExerciseImageRepository
    ///   - now: Источник текущего времени
    ///   - validate: Проверка формата изображения без привязки Core к UIKit
    init(upstream: ExerciseImageRepository, now: @escaping () -> Date = Date.init, validate: @escaping (Data) -> Bool) {
        self.upstream = upstream
        self.now = now
        self.validate = validate
        cache.countLimit = 32
        cache.totalCostLimit = 16 * 1024 * 1024
    }
    /// Возвращает непросроченную запись либо загружает и проверяет новые байты
    /// Отмена и ответ конкурируют через SingleCompletion; вызывайте метод на главной очереди
    /// - Parameters:
    ///   - exerciseID: Ключ изображения упражнения
    ///   - completion: Однократный результат на главной очереди: байты либо ошибка, включая cancelled и invalidRecord
    /// - Returns: Дескриптор отмены. Даже попадание в кэш доставляется асинхронно и может быть отменено до callback
    @discardableResult
    func fetchImage(exerciseID: String, completion: @escaping (Result<Data, Error>) -> Void) -> RequestCancelling {
        let once = SingleCompletion(completion)
        let key = exerciseID as NSString
        if let entry = cache.object(forKey: key), entry.expiresAt > now() {
            DispatchQueue.main.async { once.finish(.success(entry.data)) }
            return AnyRequestCancellation { once.finish(.failure(AppError.cancelled)) }
        }
        let request = upstream.fetchImage(exerciseID: exerciseID) { [weak self] result in
            guard let self = self, !once.isFinished else { return }
            switch result {
            case .failure(let error): once.finish(.failure(error))
            case .success(let data):
                guard !data.isEmpty, self.validate(data) else {
                    once.finish(.failure(AppError.invalidRecord(L10n.text("изображение")))); return
                }
                self.cache.setObject(Entry(data: data, expiresAt: self.now().addingTimeInterval(300)), forKey: key, cost: data.count)
                once.finish(.success(data))
            }
        }
        return AnyRequestCancellation { once.finish(.failure(AppError.cancelled)); request.cancel() }
    }

}
