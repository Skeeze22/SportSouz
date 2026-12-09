//
//  AppNavigation.swift
//  ZdravSouz
//
//  Created by Egor Griva on 31.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Меняет корневой экран без накопления вкладок и экранов авторизации
protocol AppRouting: AnyObject {
    /// Показывает рабочие вкладки авторизованного пользователя
    func showWorkspace()
    /// Показывает вход после отсутствия или завершения сессии
    func showLogin()
    /// Показывает заполнение профиля текущего пользователя
    func showRegistration()
}

/// Принимает зависимости до использования контроллером сервисов
protocol AppDependencyReceiving: AnyObject {
    /// Сервисы приложения; должны быть внедрены до загрузки представления
    var services: AppServices! { get set }
    /// Маршрутизатор корневых экранов
    var router: AppRouting? { get set }
}

/// Передаёт зависимости контроллеру и уже существующим дочерним экранам
/// Используется при старте, замене корня и подготовке segue
/// - Parameters:
///   - controller: Корневой получатель обхода
///   - services: Общий набор зависимостей
///   - router: Маршрутизатор сессии либо nil для тестов
func injectDependencies(into controller: UIViewController, services: AppServices, router: AppRouting?) {
    if let receiver = controller as? AppDependencyReceiving {
        receiver.services = services
        receiver.router = router
    }
    controller.children.forEach { injectDependencies(into: $0, services: services, router: router) }
}

/// Общая настройка внешнего вида, внедрения зависимостей и ошибок экранов UIKit
class AppViewController: UIViewController, AppDependencyReceiving {
    /// Сервисы приложения; должны быть внедрены до загрузки представления
    var services: AppServices!
    /// Слабая ссылка на корневой маршрутизатор, исключающая цикл владения экраном
    weak var router: AppRouting?

    /// Применяет общую тему и адаптивную компоновку экранов авторизации
    override func viewDidLoad() {
        super.viewDidLoad()
        (view as? AuthContentView)?.configure()
        AppTheme.apply(to: view)
    }

    /// Передаёт зависимости назначению segue, включая вложенные контроллеры
    /// - Parameters:
    ///   - segue: Переход, который собирается выполнить UIKit
    ///   - sender: Контекст перехода
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        injectDependencies(into: segue.destination, services: services, router: router)
    }
    /// Согласует шрифты полей с текущим размером текста перед показом
    /// - Parameter animated: Признак анимированного появления от UIKit
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        AppTheme.updateTextInputFonts(in: view, traits: traitCollection)
    }
    /// Обновляет шрифты ввода после изменения категории Dynamic Type
    /// - Parameter previousTraitCollection: Предыдущее окружение
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if isViewLoaded, previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            AppTheme.updateTextInputFonts(in: view, traits: traitCollection)
        }
    }
    /// Ожидающая показа ошибка с необязательным действием повтора не показывается поверх другого модального экрана
    private var pendingError: (Error, (() -> Void)?)?

    /// Пытается показать отложенную ошибку после появления экрана
    /// - Parameter animated: Признак анимированного появления от UIKit
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        presentPendingError()
    }

    /// Запускает запрос с проверкой сессии до обращения и после ответа
    /// Устаревшие поколения игнорируются. После выхода или смены пользователя результат заменяется ошибкой signedOut
    /// - Parameters:
    ///   - state: Состояние, владеющее поколением запроса и таймаутом
    ///   - phase: loading для чтения или saving для записи
    ///   - isEmpty: Проверка пустого успешного результата
    ///   - operation: Операция для исходного пользователя. Должна завершаться через переданный callback на главной очереди
    /// - Note: Вызывать на главной очереди
    func authenticatedRequest<Value>(_ state: RequestState<Value>, phase: ScreenPhase = .loading,
                                     isEmpty: @escaping (Value) -> Bool = { _ in false },
                                     operation: (SessionUser, @escaping (Result<Value, Error>) -> Void) -> Void) {
        let token = state.begin(phase)
        guard let user = services.authentication.currentUser, let context = SessionContext(user: user) else {
            state.finish(token, .failure(AppError.signedOut)); return
        }
        operation(user) { [weak self] result in
            guard let self = self, state.isCurrent(token) else { return }
            guard context.matches(self.services.authentication.currentUser) else {
                state.reset()
                state.fail(AppError.signedOut)
                return
            }
            state.finish(token, result, isEmpty: isEmpty)
        }
    }

    /// Размещает представление загрузки/ошибки поверх заданной области
    /// - Parameter host: Область покрытия; nil использует экран под заголовком. Для UIScrollView привязка идёт к frameLayoutGuide
    /// - Returns: Добавленное скрытое RequestStatusView для настройки callback и последующего render
    func installStatusView(over host: UIView? = nil) -> RequestStatusView {
        let status = RequestStatusView()
        let parent = host ?? view!
        parent.isUserInteractionEnabled = true
        parent.addSubview(status)
        status.translatesAutoresizingMaskIntoConstraints = false
        if let host = host {
            let guide = (host as? UIScrollView)?.frameLayoutGuide
            NSLayoutConstraint.activate([
                status.leadingAnchor.constraint(equalTo: guide?.leadingAnchor ?? host.leadingAnchor), status.trailingAnchor.constraint(equalTo: guide?.trailingAnchor ?? host.trailingAnchor),
                status.topAnchor.constraint(equalTo: guide?.topAnchor ?? host.topAnchor), status.bottomAnchor.constraint(equalTo: guide?.bottomAnchor ?? host.bottomAnchor)
            ])
        } else {
            NSLayoutConstraint.activate([
                status.leadingAnchor.constraint(equalTo: view.leadingAnchor), status.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                status.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 56),
                status.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
            ])
        }
        return status
    }

    /// Запоминает ошибку и показывает доступный диалог, когда экран готов
    /// Отмена не показывается; для signedOut предлагается вход вместо повтора
    /// - Parameters:
    ///   - error: Ошибка с описанием для пользователя
    ///   - retry: Необязательное действие по нажатию «Повторить»
    func showError(_ error: Error, retry: (() -> Void)? = nil) {
        if case AppError.cancelled = error { return }
        pendingError = (error, retry)
        presentPendingError()
    }
    /// Показывает один отложенный диалог, только если представление в окне и поверх нет другого контроллера
    private func presentPendingError() {
        guard isViewLoaded, view.window != nil, presentedViewController == nil,
              let (error, retry) = pendingError else { return }
        pendingError = nil
        let alert = UIAlertController(title: L10n.text("Не удалось выполнить действие"), message: error.localizedDescription, preferredStyle: .alert)
        if case AppError.signedOut = error {
            alert.addAction(UIAlertAction(title: L10n.text("Войти"), style: .default) { [weak self] _ in self?.router?.showLogin() })
        } else if let retry = retry {
            alert.addAction(UIAlertAction(title: L10n.text("Повторить"), style: .default) { _ in retry() })
        }
        alert.addAction(UIAlertAction(title: L10n.text("Закрыть"), style: .cancel))
        present(alert, animated: true)
    }
}
