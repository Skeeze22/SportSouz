//
//  enterCodeViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 30.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Подтверждает SMS-код, затем отдельно разрешает профиль для выбора регистрации или рабочих вкладок
class enterCodeViewController: AppViewController, UITextFieldDelegate {
    /// Подтверждает код или повторяет чтение профиля после успешного входа
    @IBOutlet weak var enterButtonOutlet: UIButton!
    /// Возврат, недоступный во время входа и проверки профиля
    @IBOutlet weak var backButtonOutlet: UIBarButtonItem!
    /// Текст проверки входа либо причины отказа
    @IBOutlet weak var warningLabel: UILabel!
    /// Шестизначный SMS-код до локальной проверки
    @IBOutlet weak var codeTextField: UITextField!
    /// Контекст от экрана телефона; должен быть передан до подтверждения
    var verification: PhoneVerification?
    /// Уже подтверждённый пользователь, позволяющий повторить профиль без повторного использования SMS-credential
    private var verifiedUser: SessionUser?
    /// Состояние запроса авторизации
    private let signInState = RequestState<SessionUser>()
    /// Независимое состояние чтения профиля после входа
    private let profileState = RequestState<UserProfile?>()

    /// Связывает последовательные состояния входа и загрузки профиля с интерфейсом и маршрутизацией
    override func viewDidLoad() {
        super.viewDidLoad()
        codeTextField.delegate = self
        warningLabel.numberOfLines = 0
        warningLabel.textColor = AppTheme.accent
        signInState.onChange = { [weak self] in
            guard let self = self else { return }
            self.renderState()
            if self.signInState.phase == .loaded { self.loadProfile() }
        }
        profileState.onChange = { [weak self] in
            guard let self = self else { return }
            self.renderState()
            if self.profileState.phase == .loaded { self.router?.showWorkspace() }
            else if self.profileState.phase == .empty { self.performSegue(withIdentifier: "completeRegistration", sender: nil) }
        }
        renderState()
    }
    /// Проверяет код и контекст, входит в сессию либо повторяет только неудачное чтение профиля
    /// Во время активного запроса повторное нажатие игнорируется; принятый пользователь сверяется с текущей сессией
    /// - Parameter sender: Инициатор действия UIKit
    @IBAction func enterButtonAction(_ sender: Any) {
        guard !signInState.isBusy, !profileState.isBusy else { return }
        // После входа повторяем только чтение профиля, не используя уже потреблённые данные подтверждения.
        if let user = verifiedUser, services.authentication.currentUser == user { loadProfile(); return }
        do {
            guard let verification = verification, !verification.id.isEmpty else { throw AppError.missingContext }
            let code = try VerificationCodeValidator().validate(codeTextField.text ?? "")
            view.endEditing(true)
            profileState.reset()
            let token = signInState.begin()
            services.authentication.signIn(verification: verification, code: code) { [weak self] result in
                guard let self = self else { return }
                let checked = result.flatMap { user -> Result<SessionUser, Error> in
                    guard !user.id.isEmpty, self.services.authentication.currentUser?.id == user.id else { return .failure(AppError.signedOut) }
                    return .success(user)
                }
                if case .success(let user) = checked { self.verifiedUser = user }
                self.signInState.finish(token, checked)
            }
        } catch { signInState.fail(error) }
    }
    /// Читает профиль уже авторизованного пользователя с защитой от смены сессии
    private func loadProfile() {
        authenticatedRequest(profileState, isEmpty: { $0 == nil }) { user, completion in
            services.profiles.fetchProfile(userID: user.id, completion: completion)
        }
    }
    /// Блокирует ввод на время любого из двух запросов и отображает актуальную ошибку или ожидание
    private func renderState() {
        let busy = signInState.isBusy || profileState.isBusy
        backButtonOutlet.isEnabled = !busy
        codeTextField.isEnabled = !busy
        enterButtonOutlet.isEnabled = !busy
        enterButtonOutlet.showLoading(busy)
        warningLabel.text = profileState.error?.localizedDescription ?? signInState.error?.localizedDescription ?? (busy ? L10n.text("Проверяем вход…") : nil)
        warningLabel.isHidden = warningLabel.text == nil
        if let error = profileState.error, case AppError.signedOut = error { showError(error) }
    }
    /// Сбрасывает состояния и закрывает экран только вне активных запросов
    /// - Parameter sender: Инициатор действия UIKit; значение не используется
    @IBAction func backButton(_ sender: Any) {
        guard !signInState.isBusy, !profileState.isBusy else { return }
        signInState.reset(); profileState.reset()
        view.endEditing(true)
        dismiss(animated: true)
    }
    /// Завершает ввод по Return без автоматической отправки кода
    /// - Parameter textField: Поле, получившее Return
    /// - Returns: false, поскольку стандартное действие поля заменено
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { view.endEditing(true); return false }
}
