//
//  ProfileFormViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 01.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Координирует общую форму регистрации и редактирования с независимыми состояниями загрузки и сохранения
class ProfileFormViewController: AppViewController, UITextFieldDelegate {
    /// Действие регистрации или сохранения редактируемого профиля
    @IBOutlet weak var registerButtonOutlet: UIButton!
    /// Возврат, недоступный до подтверждения записи
    @IBOutlet weak var backButtonOutlet: UIBarButtonItem!
    /// Поле сведений о здоровье
    @IBOutlet weak var heathTextField: UITextField!
    /// Выбор мужского пола
    @IBOutlet weak var muschina: Checkbox!
    /// Выбор женского пола
    @IBOutlet weak var zhenshina: Checkbox!
    /// Поле даты рождения в текстовом формате
    @IBOutlet weak var dateTextField: UITextField!
    /// Поле полного имени, несмотря на архивное имя свойства
    @IBOutlet weak var lastNameTextField: UITextField!
    /// Поле электронной почты
    @IBOutlet weak var emailTextField: UITextField!
    /// Подпись ошибок проверки, загрузки и сохранения
    @IBOutlet weak var warningLabel: UILabel!

    /// Режим формы: false создаёт профиль, true сначала требует успешной загрузки существующего
    var isEditingExistingProfile: Bool { false }
    /// Уведомляет родителя после успешного сохранения и закрытия редактора
    var onSave: (() -> Void)?
    /// Текущие редактируемые значения, включая сохранённый выбор пола
    private var draft = ProfileDraft()
    /// Исходная сессия, защищающая сохранение от смены аккаунта
    private var sessionContext: SessionContext?
    /// Типизированное представление формы
    private var form: ProfileFormView? { view as? ProfileFormView }
    /// Правила проверки и нормализации ввода профиля
    private let validator = ProfileValidator()
    /// Перекрывает форму при начальной загрузке, отсутствии профиля или ошибке
    private var loadStatus: RequestStatusView!
    /// Поколение и результат начального чтения профиля
    private let loadState = RequestState<UserProfile?>()
    /// Поколение сохранения, управляющее блокировкой формы и закрытия
    private let saveState = RequestState<Void>()

    /// Связывает представление с черновиком, сохраняет контекст сессии и при редактировании загружает профиль
    override func viewDidLoad() {
        super.viewDidLoad()
        sessionContext = SessionContext(user: services.authentication.currentUser)
        guard let form = form else { showError(AppError.missingContext); return }
        form.bind(name: lastNameTextField, date: dateTextField, email: emailTextField,
                  health: heathTextField, male: muschina, female: zhenshina, warning: warningLabel, save: registerButtonOutlet)
        form.onGenderChanged = { [weak self] gender in self?.draft.gender = gender }
        warningLabel.numberOfLines = 0
        warningLabel.textColor = AppTheme.accent
        warningLabel.isHidden = true
        [lastNameTextField, dateTextField, emailTextField, heathTextField].forEach { $0?.delegate = self }
        form.render(draft)
        loadStatus = installStatusView()
        loadStatus.onRetry = { [weak self] in
            guard let self = self else { return }
            if self.loadState.phase == .empty { self.router?.showRegistration() }
            else if let error = self.loadState.error, case AppError.signedOut = error { self.router?.showLogin() }
            else { self.loadProfile() }
        }
        loadState.onChange = { [weak self] in self?.renderState() }
        saveState.onChange = { [weak self] in self?.renderState() }
        if isEditingExistingProfile { loadProfile() } else { renderState() }
    }

    /// Запрашивает профиль текущего пользователя; отсутствие записи отличается от ошибки чтения
    private func loadProfile() {
        authenticatedRequest(loadState, isEmpty: { $0 == nil }) { user, completion in
            services.profiles.fetchProfile(userID: user.id, completion: completion)
        }
    }

    /// Проверяет сессию и поля, затем создаёт или обновляет профиль
    /// При неуспешном начальном чтении редактор повторяет чтение вместо перезаписи неизвестных данных
    /// - Parameter sender: Инициатор действия UIKit; значение не используется
    @IBAction func registerButtonAction(_ sender: Any) {
        guard !loadState.isBusy, !saveState.isBusy else { return }
        // Ошибка начального чтения не должна привести к перезаписи неизвестного профиля пустой формой.
        if isEditingExistingProfile, loadState.phase != .loaded { loadProfile(); return }
        guard sessionContext?.matches(services.authentication.currentUser) == true else { saveState.fail(AppError.signedOut); return }
        view.endEditing(true)
        guard let form = form else { saveState.fail(AppError.missingContext); return }
        do {
            draft = try validator.validate(form.read(gender: draft.gender))
            authenticatedRequest(saveState, phase: .saving) { user, completion in
                if isEditingExistingProfile { services.profiles.updateProfile(userID: user.id, draft: draft, completion: completion) }
                else { services.profiles.createProfile(userID: user.id, draft: draft, completion: completion) }
            }
        } catch { saveState.fail(error) }
    }

    /// Отображает результат и блокировки, сохраняя введённые значения при ошибке
    /// Редактор закрывается только после подтверждения записи
    private func renderState() {
        let busy = loadState.isBusy || saveState.isBusy
        form?.setEnabled(!busy)
        if #available(iOS 13.0, *) { isModalInPresentation = saveState.isBusy }
        backButtonOutlet.isEnabled = !saveState.isBusy
        registerButtonOutlet.isEnabled = !busy
        registerButtonOutlet.showLoading(saveState.isBusy)
        if loadState.phase == .loaded, let profile = loadState.value ?? nil, saveState.phase == .idle {
            draft = ProfileDraft(profile: profile)
            form?.render(draft)
        }
        loadStatus.render(loadState.phase, message: loadState.error?.localizedDescription ?? (loadState.phase == .empty ? L10n.text("Профиль не найден") : L10n.text("Загрузка профиля…")))
        let error = saveState.error ?? loadState.error
        warningLabel.text = error?.localizedDescription ?? (busy ? (saveState.isBusy ? L10n.text("Сохранение…") : L10n.text("Загрузка профиля…")) : nil)
        if loadState.phase == .empty { warningLabel.text = L10n.text("Профиль не найден. Повторите загрузку или вернитесь назад.") }
        warningLabel.isHidden = warningLabel.text == nil
        if let error = error, case AppError.signedOut = error { showError(error) }
        if saveState.phase == .loaded {
            if isEditingExistingProfile {
                dismiss(animated: true, completion: onSave)
            } else { router?.showWorkspace() }
        }
    }
    /// Завершает ввод и возвращает назад, если сохранение не выполняется
    /// - Parameter sender: Инициатор действия UIKit
    @IBAction func backButton(_ sender: Any) {
        guard !saveState.isBusy else { return }
        loadState.reset()
        view.endEditing(true)
        if presentingViewController != nil { dismiss(animated: true) }
        else { router?.showLogin() }
    }
    /// Закрывает ввод по Return без запуска сохранения
    /// - Parameter textField: Поле, получившее Return
    /// - Returns: false: стандартное действие поля заменено завершением редактирования
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { view.endEditing(true); return false }
}
