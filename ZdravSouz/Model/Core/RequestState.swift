//
//  RequestState.swift
//  ZdravSouz
//
//  Created by Egor Griva on 04.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation

/// Состояние отображения операции чтения или сохранения
enum ScreenPhase: Equatable {
    case idle, loading, loaded, empty, saving, error
    /// true только во время загрузки или сохранения.
    var isBusy: Bool { self == .loading || self == .saving }
}

/// Управляет одним поколением запроса и состоянием его отображения
/// Поздние и повторные ответы игнорируются
final class RequestState<Value> {
    /// Текущая фаза операции; изменяется переходами этого объекта
    private(set) var phase: ScreenPhase = .idle
    /// Последнее успешное значени
    private(set) var value: Value?
    /// Последняя принятая ошибка; очищается при новом запросе или успешном ответе
    private(set) var error: Error?
    /// Монотонный номер поколения, отделяющий актуальный ответ от устаревшего.
    private var revision = 0
    /// Отложенный таймаут текущего запроса
    private var deadline: DispatchWorkItem?
    /// Синхронное уведомление после каждого принятого переход
    var onChange: (() -> Void)?
    /// true только во время загрузки или сохранения
    var isBusy: Bool { phase.isBusy }
    /// Начинает новое поколение операции и отменяет предыдущий таймер
    /// Сетевой запрос предыдущего поколения не отменяется: его результат лишь перестаёт приниматься
    /// - Parameters:
    ///   - phase: Начальная фаза loading или saving; другое значение нарушает precondition
    ///   - timeout: Время до ошибки timedOut в секундах; значение не больше нуля отключает таймер
    /// - Returns: Токен поколения для последующих finish, expire и isCurrent
    @discardableResult
    func begin(_ phase: ScreenPhase = .loading, timeout: TimeInterval = 30) -> Int {
        precondition(phase.isBusy)
        revision += 1
        deadline?.cancel()
        self.phase = phase
        error = nil
        let token = revision
        if timeout > 0 {
            let work = DispatchWorkItem { [weak self] in self?.expire(token) }
            deadline = work
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: work)
        }
        onChange?()
        return token
    }
    /// Проверяет актуальность ответа без изменения состояния
    /// - Parameter token: Токен, полученный из begin
    /// - Returns: true, пока токен совпадает с текущим поколением и операция занята
    func isCurrent(_ token: Int) -> Bool { revision == token && isBusy }
    /// Принимает результат актуального запроса и уведомляет наблюдателя один раз
    /// - Parameters:
    ///   - token: Токен поколения завершаемой операции
    ///   - result: Успешное значение или ошибка операции
    ///   - isEmpty: Определяет, нужно ли показать empty вместо loaded для успешного значения
    /// - Returns: true, если результат принят; false для устаревшего
    @discardableResult
    func finish(_ token: Int, _ result: Result<Value, Error>, isEmpty: (Value) -> Bool = { _ in false }) -> Bool {
        guard isCurrent(token) else { return false }
        deadline?.cancel()
        deadline = nil
        switch result {
        case .success(let value): self.value = value; error = nil; phase = isEmpty(value) ? .empty : .loaded
        case .failure(let error): self.error = error; phase = .error
        }
        onChange?()
        return true
    }
    /// Создаёт новое поколение и сразу переводит его в ошибку без таймера
    /// - Parameter error: Локальная ошибка, которую нужно отобразить вместо текущего запроса
    func fail(_ error: Error) {
        let token = begin(timeout: 0)
        finish(token, .failure(error))
    }
    /// Завершает актуальное поколение ошибкой таймаута
    /// - Parameter token: Поколение, для которого истекло ожидание
    func expire(_ token: Int) { finish(token, .failure(AppError.timedOut)) }
    /// Инвалидирует ответы и таймер, очищает значение и ошибку, затем сообщает о фазе idle
    func reset() {
        revision += 1
        deadline?.cancel()
        deadline = nil
        value = nil
        error = nil
        phase = .idle
        onChange?()
    }
    /// Отменяет оставшийся таймер при освобождении состояния
    deinit { deadline?.cancel() }
}

/// Дескриптор явной отмены операции
protocol RequestCancelling: AnyObject {
    /// Запрашивает отмену
    func cancel()
}
/// Адаптирует замыкание к дескриптору отмены, выполняя действие не более одного раза
final class AnyRequestCancellation: RequestCancelling {
    /// Ещё не выполненное действие отмены; nil после первого cancel()
    private var action: (() -> Void)?
    /// Сохраняет действие до явного вызова отмены
    /// - Parameter action: Освобождение ресурса или отмена транспорта
    init(_ action: @escaping () -> Void = {}) { self.action = action }
    /// Забирает и очищает сохранённое действие перед вызовом, защищая от повторной отмены
    func cancel() { let callback = action; action = nil; callback?() }
}

/// Арбитр результата и отмены: доставляет только первый принятый результат на главной очереди
final class SingleCompletion<Value> {
    /// Единственный ещё не вызванный обработчик
    private var completion: ((Result<Value, Error>) -> Void)?
    /// Признак того, что обработчик уже забран
    var isFinished: Bool { completion == nil }
    /// Сохраняет получателя первого результата
    /// - Parameter completion: Обработчик успеха, ошибки или отмены
    init(_ completion: @escaping (Result<Value, Error>) -> Void) { self.completion = completion }
    /// Доставляет первый результат и освобождает обработчик; вызов с другой очереди перенаправляется на главную
    /// - Parameter result: Результат, конкурирующий с ответом транспорта или отменой
    func finish(_ result: Result<Value, Error>) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [self] in finish(result) }
            return
        }
        let callback = completion
        completion = nil
        callback?(result)
    }
}
