//
//  TrainingListViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 05.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Общая логика таблиц тренировок на сегодня и на выбранный день с защитой контекста сессии и даты
class TrainingListViewController: AppViewController, UITableViewDataSource, UITableViewDelegate {
    /// Таблица назначений с автоматической высотой и явным пустым состоянием
    @IBOutlet weak var tableView: UITableView!
    /// Зафиксированный календарный день
    var day: TrainingDay?
    /// Принятые назначения текущего пользователя и дня
    private var items: [ScheduledExercise] = []
    /// Пользовательское обновление списка жестом протягивания
    private let refreshControl = UIRefreshControl()
    /// Поколение загрузки и последнее успешное значение списка
    private let request = RequestState<[ScheduledExercise]>()
    /// Фоновое представление загрузки, ошибки или отсутствия тренировок
    private let status = RequestStatusView()
    /// Сессия, для которой был начат последний запрос
    private var loadedContext: SessionContext?
    /// Фактический день последнего запроса, даже если day равен nil
    private var loadedDay: TrainingDay?
    /// Наблюдатели смены дня, активности и часового пояса; снимаются в deinit
    private var observers: [NSObjectProtocol] = []

    /// Настраивает таблицу и состояния, подписывается на события актуальности дня и запускает чтение
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 140
        tableView.separatorStyle = .none
        tableView.backgroundColor = AppTheme.canvas
        tableView.allowsSelection = true
        tableView.delegate = self
        tableView.dataSource = self
        tableView.refreshControl = refreshControl
        tableView.backgroundView = status
        refreshControl.addTarget(self, action: #selector(refresh), for: .valueChanged)
        status.onRetry = { [weak self] in self?.retry() }
        request.onChange = { [weak self] in self?.renderState() }
        for name in [UIApplication.significantTimeChangeNotification, UIApplication.didBecomeActiveNotification, NSNotification.Name.NSSystemTimeZoneDidChange] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.refreshTodayIfNeeded() })
        }
        loadSchedule()
    }
    /// Обновляет данные после смены пользователя или календарного «сегодня»
    /// - Parameter animated: Признак анимированного появления от UIKit
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if loadedContext?.matches(services.authentication.currentUser) != true { loadSchedule() }
        else { refreshTodayIfNeeded() }
    }
    /// Повторяет запрос только для режима «сегодня», если календарный день уже сменился
    private func refreshTodayIfNeeded() {
        guard day == nil, loadedDay != TrainingDay(date: Date()) else { return }
        loadSchedule()
    }
    /// Запускает новое поколение чтения по жесту обновления
    @objc private func refresh() { loadSchedule() }
    /// Повторяет чтение либо направляет ко входу, если ошибка означает завершённую сессию
    private func retry() {
        if let error = request.error, case AppError.signedOut = error { router?.showLogin() }
        else { loadSchedule() }
    }
    /// Определяет день и сессию запроса, очищая прежние записи при смене контекста
    /// Запрос в том же контексте сохраняет последние успешные данные до принятия нового ответа
    private func loadSchedule() {
        let targetDay = day ?? TrainingDay(date: Date())
        let context = SessionContext(user: services.authentication.currentUser)
        if loadedDay != targetDay || loadedContext != context {
            items = []
            request.reset()
            tableView.reloadData()
        }
        loadedDay = targetDay
        loadedContext = context
        authenticatedRequest(request, isEmpty: { $0.isEmpty }) { user, completion in
            services.trainings.fetchSchedule(userID: user.id, day: targetDay, completion: completion)
        }
    }
    /// Отображает принятый список и состояние запроса
    private func renderState() {
        if !request.isBusy { refreshControl.endRefreshing() }
        if request.phase == .loaded || request.phase == .empty {
            items = request.value ?? []
            tableView.reloadData()
        }
        if let error = request.error, case AppError.signedOut = error { items = []; tableView.reloadData() }
        let empty = L10n.text("На этот день тренировок нет")
        status.render(request.phase, message: request.error?.localizedDescription ?? (request.phase == .empty ? empty : L10n.text("Загрузка тренировок…")))
        if request.phase == .error, !items.isEmpty, let error = request.error {
            showError(error, retry: { [weak self] in self?.retry() })
        }
    }
    /// Сообщает число принятых назначений
    ///
    /// - Parameters:
    ///   - tableView: Таблица, запросившая данные
    ///   - section: Раздел таблицы
    ///
    /// - Returns: Количество элементов items.
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }
    /// Настраивает карточку и действия, проверяющие актуальность дня и пользователя перед переходом
    /// - Parameters:
    ///   - tableView: Таблица, создающая ячейку
    ///   - indexPath: Позиция запрашиваемого назначения
    /// - Returns: Карточка назначения либо резервная ячейка с описанием ошибки конфигурации
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard items.indices.contains(indexPath.row),
              let cell = tableView.dequeueReusableCell(withIdentifier: "trainingCell", for: indexPath) as? TrainingTableViewCell else {
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.textLabel?.text = L10n.text("Не удалось показать тренировку")
            return cell
        }
        let item = items[indexPath.row]
        cell.configure(item, onOpen: { [weak self] in
            guard let self = self, self.isCurrentDayContext() else { return }
            self.performSegue(withIdentifier: "trainingDetails", sender: item)
        }, onInfo: { [weak self] in
            guard let self = self, self.isCurrentDayContext() else { return }
            self.performSegue(withIdentifier: "exerciseInstructions", sender: item.exercise)
        })
        return cell
    }
    /// Проверяет, можно ли открыть текущие записи, не показывая данные прошлого дня или пользователя
    /// - Returns: true для актуального контекста; false после запуска обновления дня или очистки данных завершённой сессии
    private func isCurrentDayContext() -> Bool {
        if day == nil, loadedDay != TrainingDay(date: Date()) { loadSchedule(); return false }
        guard loadedContext?.matches(services.authentication.currentUser) == true else {
            items = []; request.reset(); tableView.reloadData()
            request.fail(AppError.signedOut)
            return false
        }
        return true
    }
    /// Снимает визуальный выбор строки и открывает задание только в актуальном контексте
    /// - Parameters:
    ///   - tableView: Таблица, в которой выбрана строка
    ///   - indexPath: Позиция выбранного назначения
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard isCurrentDayContext(), items.indices.contains(indexPath.row) else { return }
        performSegue(withIdentifier: "trainingDetails", sender: items[indexPath.row])
    }
    /// Передаёт модель в задание/инструкцию и связывает успешное сохранение с обновлением списка
    /// - Parameters:
    ///   - segue: Подготавливаемый переход UIKit
    ///   - sender: Модель выбранного назначения или упражнения, когда она нужна следующему экрану
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        (segue.destination as? trainingInstructionViewController)?.exercise = sender as? Exercise
        if let controller = segue.destination as? trainingFullViewController {
            controller.item = sender as? ScheduledExercise
            controller.onSave = { [weak self] in self?.loadSchedule() }
        }
    }
    /// Отписывает список от событий времени и активности приложения
    deinit { observers.forEach(NotificationCenter.default.removeObserver) }
}
