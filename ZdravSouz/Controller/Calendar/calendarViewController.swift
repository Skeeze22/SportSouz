//
//  calendarViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 15.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Загружает дни назначений и имя пользователя, отображает календарь и открывает список только по явному нажатию даты
class calendarViewController: AppViewController {
    /// Имя пользователя либо состояние доступности профиля
    @IBOutlet weak var FILabel: UILabel!
    /// Индикатор чтения профиля
    @IBOutlet weak var activityIndicator: UIActivityIndicatorView!

    /// Индикатор запроса дней с назначениями
    @IBOutlet weak var activityIndicatorCalendar: UIActivityIndicatorView!
    /// Стандартное действие обновления профиля и календаря
    @IBOutlet weak var refresher: UIBarButtonItem!
    /// Заголовок отображаемого месяца и действия его перелистывания
    @IBOutlet weak var monthHeaderView: VAMonthHeaderView!
    /// Семь подписей дней недели с учётом начала недели
    @IBOutlet weak var weekDaysView: VAWeekDaysView!
    /// Текущая сетка VACalendar, пересоздаваемая при смене календарного окружения
    private var calendarView: VACalendarView!
    /// Ограничение высоты шести недель, пересчитываемое для Dynamic Type
    private var calendarHeight: NSLayoutConstraint?
    /// Наблюдатели значимой смены времени и часового пояса
    private var observers: [NSObjectProtocol] = []
    /// День последнего явного нажатия пользователя для следующего segue
    private var selectedDay: TrainingDay?
    /// Независимое состояние чтения имени пользователя
    private let profileState = RequestState<UserProfile?>()
    /// Состояние чтения уникальных дней назначений, преобразованных в Date
    private let daysState = RequestState<[Date]>()
    /// Состояние над отдельным контейнером сетки; страницы месяцев не могут перехватить retry
    private var status: RequestStatusView!
    /// Явное сообщение об отсутствии назначений при доступном календаре
    private let emptyLabel = UILabel()
    /// Единый григорианский календарь приложения с текущим часовым поясом
    private var appCalendar: Calendar { AppCalendar.current }

    /// Создаёт календарь, подписывается на смену времени и запускает независимые чтения профиля и назначений
    override func viewDidLoad() {
        super.viewDidLoad()
        configureCalendar()
        profileState.onChange = { [weak self] in self?.renderProfile() }
        daysState.onChange = { [weak self] in self?.renderDays() }
        for name in [UIApplication.significantTimeChangeNotification, NSNotification.Name.NSSystemTimeZoneDidChange] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self = self else { return }
                self.configureCalendar()
                self.daysState.reset()
                self.loadDays()
            })
        }
        loadProfile()
        loadDays()
    }
    /// Строит новую сетку с календарём приложения и адаптивным контейнером статуса
    /// Запрашивает setup; построение страниц откладывается до ненулевого размера
    private func configureCalendar() {
        status?.removeFromSuperview()
        calendarView?.removeFromSuperview()
        let formatter = DateFormatter()
        formatter.calendar = appCalendar
        formatter.timeZone = appCalendar.timeZone
        formatter.dateFormat = "LLLL yyyy"
        formatter.locale = Locale(identifier: "ru_RU")
        monthHeaderView.appearance = VAMonthHeaderViewAppearance(monthFont: AppTheme.font(.headline), monthTextColor: AppTheme.ink, previousButtonImage: AppIcon.back.image, nextButtonImage: AppIcon.next.image, dateFormatter: formatter)
        monthHeaderView.delegate = self
        weekDaysView.appearance = VAWeekDaysViewAppearance(symbolsType: .veryShort, weekDayTextColor: AppTheme.secondary, weekDayTextFont: UIFont.systemFont(ofSize: 12), calendar: appCalendar)
        calendarView = VACalendarView(frame: .zero, calendar: VACalendar(selectedDate: nil, calendar: appCalendar))
        calendarView.showDaysOut = true
        calendarView.selectionStyle = .multi
        calendarView.monthDelegate = monthHeaderView
        calendarView.dayViewAppearanceDelegate = self
        calendarView.monthViewAppearanceDelegate = self
        calendarView.calendarDelegate = self
        calendarView.scrollDirection = .horizontal
        monthHeaderView.removeConstraints(monthHeaderView.constraints)
        weekDaysView.removeConstraints(weekDaysView.constraints.filter { $0.secondItem == nil && $0.firstItem === weekDaysView })
        emptyLabel.text = L10n.text("Запланированных тренировок нет")
        emptyLabel.font = AppTheme.font()
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.numberOfLines = 0
        emptyLabel.isHidden = daysState.phase != .empty
        refresher.accessibilityLabel = L10n.text("Обновить календарь")
        calendarHeight = calendarView.heightAnchor.constraint(equalToConstant: 6 * max(44, AppTheme.font().lineHeight + 20))
        calendarHeight?.isActive = true
        // Статус находится вне прокручиваемых страниц: пересозданные месяцы
        // не должны закрывать сообщение и перехватывать касания кнопки повтора
        let calendarContainer = UIView()
        calendarContainer.addSubview(calendarView)
        calendarView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            calendarView.topAnchor.constraint(equalTo: calendarContainer.topAnchor),
            calendarView.bottomAnchor.constraint(equalTo: calendarContainer.bottomAnchor),
            calendarView.leadingAnchor.constraint(equalTo: calendarContainer.leadingAnchor),
            calendarView.trailingAnchor.constraint(equalTo: calendarContainer.trailingAnchor)
        ])
        ScreenLayout.install(in: view, views: [FILabel, activityIndicator, CardView.containing([monthHeaderView]), weekDaysView,
                                              calendarContainer, activityIndicatorCalendar, emptyLabel])
        calendarView.setup()
        status = installStatusView(over: calendarContainer)
        status.onRetry = { [weak self] in
            guard let self = self else { return }
            if let error = self.daysState.error, case AppError.signedOut = error { self.router?.showLogin() }
            else { self.loadDays() }
        }
        view.setNeedsLayout()
    }
    /// Удаляет наблюдателей времени и часового пояса
    deinit { observers.forEach(NotificationCenter.default.removeObserver) }
    /// Пересчитывает высоту недель и геометрию текущего месяца после смены Dynamic Type
    ///
    /// - Parameter previousTraitCollection: Предыдущее окружение UIKi
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard isViewLoaded, previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory else { return }
        calendarHeight?.constant = 6 * max(44, AppTheme.font().lineHeight + 20)
        calendarView?.relayoutPreservingVisibleMonth()
    }
    /// Читает профиль для имени пользователя; отсутствие записи считается empty
    private func loadProfile() {
        authenticatedRequest(profileState, isEmpty: { $0 == nil }) { user, completion in
            services.profiles.fetchProfile(userID: user.id, completion: completion)
        }
    }
    /// Показывает имя или пояснение недоступного профиля и предлагает повтор при ошибке
    private func renderProfile() {
        if profileState.isBusy { activityIndicator.startAnimating() } else { activityIndicator.stopAnimating() }
        activityIndicator.isHidden = !profileState.isBusy
        if profileState.phase == .loaded { FILabel.text = (profileState.value ?? nil)?.name }
        if profileState.phase == .empty { FILabel.text = L10n.text("Профиль не заполнен") }
        if let error = profileState.error {
            FILabel.text = L10n.text("Профиль недоступен")
            showError(error, retry: { [weak self] in self?.loadProfile() })
        }
    }
    /// Читает дни назначений, удаляет повторы и проверяет представимость каждого дня в календаре приложения
    private func loadDays() {
        authenticatedRequest(daysState, isEmpty: { $0.isEmpty }) { user, completion in
            services.trainings.fetchTrainingDays(userID: user.id) { result in
                completion(result.flatMap { days in
                    Result {
                        try Set(days).sorted().map { day in
                            guard let date = day.date(in: AppCalendar.current) else { throw AppError.invalidRecord(L10n.text("дата тренировки")) }
                            return date
                        }
                    }
                })
            }
        }
    }
    /// Обновляет выделение дней только по принятому результату; пустое расписание оставляет календарь доступным
    private func renderDays() {
        if daysState.isBusy { activityIndicatorCalendar.startAnimating() } else { activityIndicatorCalendar.stopAnimating() }
        activityIndicatorCalendar.isHidden = !daysState.isBusy
        emptyLabel.isHidden = daysState.phase != .empty
        status.render(daysState.phase == .empty ? .loaded : daysState.phase, message: daysState.error?.localizedDescription ?? L10n.text("Загрузка календаря…"))
        if daysState.phase == .loaded || daysState.phase == .empty { calendarView.selectDates(daysState.value ?? []) }
        if let error = daysState.error, case AppError.signedOut = error { calendarView.selectDates([]); FILabel.text = nil }
    }
    /// Обновляет имя пользователя и список дней независимыми запросами
    /// - Parameter sender: Инициатор действия UIKit; значение не используется.
    @IBAction func refresherAction(_ sender: Any) { loadProfile(); loadDays() }
    /// Передаёт выбранный день контейнеру списка и включает возврат для календарного сенария
    /// - Parameters:
    ///   - segue: Подготавливаемый переход UIKit
    ///   - sender: Модель выбранного назначения или упражнения, когда она нужна следующему экрану
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        if let controller = segue.destination as? currentDayViewController {
            controller.day = selectedDay ?? TrainingDay(date: Date(), calendar: appCalendar)
            controller.showsBackButton = true
        }
        if let controller = segue.destination as? selecterdDayViewController, let day = selectedDay { controller.day = day }
    }
}

// MARK: - Перелистывание месяцев
extension calendarViewController: VAMonthHeaderViewDelegate {
    /// Перелистывает сетку к следующему доступному месяцу
    func didTapNextMonth() {
        calendarView.nextMonth()
    }
    /// Перелистывает сетку к предыдущему доступному месяцу
    func didTapPreviousMonth() {
        calendarView.previousMonth()
    }
    
}
// MARK: - Оформление месяцев
extension calendarViewController: VAMonthViewAppearanceDelegate {
    /// Задаёт левый внутренний отступ месяца
    /// - Returns: 10 pt
    func leftInset() -> CGFloat {
        return 10.0
    }
    /// Задаёт правый внутренний отступ месяца
    /// - Returns: 10 pt
    func rightInset() -> CGFloat {
        return 10.0
    }
    /// Задаёт шрифт заголовка для вертикального режима компонента
    /// - Returns: Системный headline с Dynamic Type
    func verticalMonthTitleFont() -> UIFont {
        return AppTheme.font(.headline)
    }
    /// Задаёт цвет обычного заголовка вертикального месца
    /// - Returns: Основной цвет текста
    func verticalMonthTitleColor() -> UIColor {
        return AppTheme.ink
    }
    
    /// Задаёт цвет заголовка текущего месяца в вертикальном режиме
    /// - Returns: Акцентный цвет приложения
    func verticalCurrentMonthTitleColor() -> UIColor {
        return AppTheme.accent
    }
    
}
// MARK: - Оформление дней
extension calendarViewController: VADayViewAppearanceDelegate {
    
    /// Подбирает шрифт цифр для семиколоночной сетки
    /// - Parameter state: Состояние дня VACalendar
    /// - Returns: Системный body, масштабированный до 28 pt
    func font(for state: VADayState) -> UIFont {
        // Семь колонок помещаются на телефоне
        UIFontMetrics(forTextStyle: .body).scaledFont(for: UIFont.systemFont(ofSize: 17), maximumPointSize: 28, compatibleWith: traitCollection)
    }
    /// Выбирает цвет цифры по доступности и выделению дня
    /// - Parameter state: Состояние дня VACalendar
    /// - Returns: Белый для выделенного дня, приглушённый для чужого месяца/недоступного дня, основной для обычного
    func textColor(for state: VADayState) -> UIColor {
        switch state {
        case .out:
            return UIColor(red: 214 / 255, green: 214 / 255, blue: 219 / 255, alpha: 1.0)
        case .selected:
            return .white
        case .unavailable:
            return .lightGray
        default:
            return AppTheme.ink
        }
    }
    
    /// Выбирает фон выделения дня с назначением
    /// - Parameter state: Состояние дня VACalendar
    /// - Returns: Акцентный цвет для selected, прозрачный для остальных состояний
    func textBackgroundColor(for state: VADayState) -> UIColor {
        switch state {
        case .selected:
            return AppTheme.accent
        default:
            return .clear
        }
    }
    
    /// Задаёт форму выделенного дня
    /// - Returns: Круглая область выделения
    func shape() -> VADayShape {
        return .circle
    }

    
}
extension calendarViewController: VACalendarViewDelegate {

    /// Фиксирует явно нажатый день и открывает соответствующий список, если другой экран ещё не показан
    /// - Parameter date: Дата пользовательского нажатия; сегодня определяется календарём приложения
    func didTapDate(_ date: Date) {
        guard presentedViewController == nil else { return }
        selectedDay = TrainingDay(date: date, calendar: appCalendar)
        let today = appCalendar.isDateInToday(date)
        performSegue(withIdentifier: today ? "todayTraining" : "selectedDayTraining", sender: nil)
    }
}
