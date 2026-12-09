//
//  appContainerViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 23.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Владеет одним корневым экраном и заменяет его после входа или заполнения профиля, не накапливая вкладки
class appContainerViewController: AppViewController, AppRouting {
    /// Защищает начальное разрешение сессии от повторного viewDidAppear
    private var started = false
    /// Состояние проверки профиля текущей сессии
    private let request = RequestState<UserProfile?>()
    /// Отображает проверку входа и ошибку с возможностью повтора
    private var status: RequestStatusView!

    /// Устанавливает состояние проверки сессии и действие повтора
    override func viewDidLoad() {
        super.viewDidLoad()
        status = installStatusView()
        status.onRetry = { [weak self] in self?.resolveSession() }
        request.onChange = { [weak self] in self?.renderState() }
    }

    /// Один раз запускает выбор начального экрана после появления контейнера
    /// - Parameter animated: Признак анимированного появления от UIKit
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started else { return }
        started = true
        resolveSession()
    }

    /// Показывает вход без сессии; при наличии пользователя читает профиль для выбора регистрации или рабочих вкладок
    private func resolveSession() {
        guard services.authentication.currentUser != nil else { showLogin(); return }
        authenticatedRequest(request, isEmpty: { $0 == nil }) { user, completion in
            services.profiles.fetchProfile(userID: user.id, completion: completion)
        }
    }
    /// Показывает состояние проверки и выбирает корневой экран только по принятому результату
    private func renderState() {
        status.render(request.phase, message: request.error?.localizedDescription ?? L10n.text("Проверяем вход…"))
        switch request.phase {
        case .loaded: showWorkspace()
        case .empty: showRegistration()
        case .error:
            if let error = request.error, case AppError.signedOut = error { showLogin() }
        default: break
        }
    }
    /// Устанавливает регистрацию для текущего пользователя; без сессии возвращает ко входу
    func showRegistration() {
        guard services.authentication.currentUser != nil else { showLogin(); return }
        installScreen("RegistrationScreen")
    }

    /// Связывает уведомления с текущим пользователем и устанавливает рабочие вкладки; без сессии показывает вход
    func showWorkspace() {
        guard services.authentication.currentUser != nil else { showLogin(); return }
        services.notifications.associateDevice(with: services.authentication.currentUser?.id)
        services.notifications.requestPermissionIfNeeded { _ in }
        installScreen("Workspace")
    }

    /// Снимает привязку пользователя у уведомлений и устанавливает экран входа
    func showLogin() {
        services.notifications.associateDevice(with: nil)
        installScreen("LoginScreen")
    }

    /// Отменяет актуальность проверки, закрывает модальные экраны и заменяет единственного дочернего контроллера
    /// - Parameter identifier: Storyboard-идентификатор нового корневого экрана
    private func installScreen(_ identifier: String) {
        request.reset()
        let install = { [weak self] in
            guard let self = self, let screen = self.storyboard?.instantiateViewController(withIdentifier: identifier) else { return }
            injectDependencies(into: screen, services: self.services, router: self)
            self.children.forEach { child in
                child.willMove(toParent: nil)
                child.view.removeFromSuperview()
                child.removeFromParent()
            }
            self.addChild(screen)
            self.view.addSubview(screen.view)
            screen.view.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                screen.view.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
                screen.view.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
                screen.view.topAnchor.constraint(equalTo: self.view.topAnchor),
                screen.view.bottomAnchor.constraint(equalTo: self.view.bottomAnchor)
            ])
            screen.didMove(toParent: self)
        }
        if presentedViewController != nil || children.contains(where: { $0.presentedViewController != nil }) {
            dismiss(animated: false, completion: install)
        } else { install() }
    }
}
