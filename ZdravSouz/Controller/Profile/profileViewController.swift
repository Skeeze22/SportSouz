//
//  profileViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 02.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Загружает кабинет, открывает редактор и завершает сессию через сервис авторизации
class profileViewController: AppViewController {
    /// Внешняя ссылка на радио
    @IBOutlet weak var radioButton: UIButton!
    /// Имя пользователя или предложение заполнить профиль
    @IBOutlet weak var fioLabel: UILabel!
    /// Дата рождения либо подпись её отсутствия
    @IBOutlet weak var dateLabel: UILabel!
    /// Телефон из текущей сессии авторизации
    @IBOutlet weak var telLabel: UILabel!
    /// Электронная почта из профиля
    @IBOutlet weak var emailLabel: UILabel!
    /// Пол из профиля либо подпись его отсутствия
    @IBOutlet weak var genderLabel: UILabel!
    /// Внешняя ссылка ВКонтакте
    @IBOutlet weak var vkButton: UIButton!
    /// Внешняя ссылка Instagram
    @IBOutlet weak var instButton: UIButton!
    /// Индикатор запроса профиля
    @IBOutlet weak var activityIndicator: UIActivityIndicatorView!

    /// Актуальное поколение чтения профиля
    private let request = RequestState<UserProfile?>()
    /// Покрывает кабинет при загрузке, ошибке или отсутствующем профиле
    private var status: RequestStatusView!

    /// Собирает представление кабинета и связывает повтор с загрузкой, входом или заполнением профиля
    override func viewDidLoad() {
        super.viewDidLoad()
        (view as? ProfileContentView)?.configure(labels: [fioLabel, dateLabel, telLabel, emailLabel, genderLabel], social: [vkButton, instButton, radioButton], indicator: activityIndicator)
        status = installStatusView()
        status.onRetry = { [weak self] in
            guard let self = self else { return }
            if self.request.phase == .empty { self.router?.showRegistration() }
            else if let error = self.request.error, case AppError.signedOut = error { self.router?.showLogin() }
            else { self.loadProfile() }
        }
        request.onChange = { [weak self] in self?.renderState() }
        loadProfile()
    }
    /// Запрашивает профиль текущей сессии
    private func loadProfile() {
        authenticatedRequest(request, isEmpty: { $0 == nil }) { user, completion in
            services.profiles.fetchProfile(userID: user.id, completion: completion)
        }
    }
    /// Показывает состояние запроса и заполняет кабинет только принятым профилем с понятными заменами отсутствующих полей
    private func renderState() {
        if request.isBusy { activityIndicator.startAnimating() } else { activityIndicator.stopAnimating() }
        activityIndicator.isHidden = !request.isBusy
        status.render(request.phase, message: request.error?.localizedDescription ?? (request.phase == .empty ? L10n.text("Профиль не найден") : L10n.text("Загрузка профиля…")), actionTitle: request.phase == .empty ? L10n.text("Заполнить профиль") : L10n.text("Повторить"))
        guard request.phase == .loaded, let profile = request.value ?? nil else { return }
        fioLabel.text = profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? L10n.text("Заполните профиль") : profile.name
        dateLabel.text = L10n.format("Дата рождения: %@", BirthDateCodec.parse(profile.birthDateText) == nil ? L10n.text("Не указана") : profile.birthDateText)
        emailLabel.text = L10n.format("E-mail: %@", profile.email.isEmpty ? L10n.text("Не указан") : profile.email)
        telLabel.text = L10n.format("Тел: %@", services.authentication.currentUser?.phoneNumber ?? L10n.text("Не указан"))
        genderLabel.text = L10n.format("Пол: %@", profile.gender.map { L10n.text($0.rawValue) } ?? L10n.text("Не указан"))
    }
    /// Открывает радио через сервис внешних ссылок
    @IBAction func radioButtonAction(_ sender: Any) { services.links.open(.radio) }
    /// Открывает страницу клуба ВКонтакте.
    @IBAction func vkButton(_ sender: Any) { services.links.open(.vk) }
    /// Открывает страницу клуба в Instagram
    @IBAction func instButton(_ sender: Any) { services.links.open(.instagram) }
    /// Показывает редактор загруженного профиля
    /// - Parameter sender: Инициатор действия UIKi
    @IBAction func editProfileButtonAction(_ sender: Any) { performSegue(withIdentifier: "editProfile", sender: nil) }
    /// Завершает сессию и показывает вход только при успешном signOut; ошибку показывает в диалоге
    @IBAction func exitProfileAction(_ sender: Any) {
        do { try services.authentication.signOut(); router?.showLogin() }
        catch { showError(error) }
    }
    /// Настраивает редактор так, чтобы после успешного сохранения кабинет заново загрузил профиль
    /// - Parameters:
    ///   - segue: Подготавливаемый переход UIKit
    ///   - sender: Контекст перехода; значение используется только при необходимости передать модель
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        if let editor = segue.destination as? RedactProfileViewController {
            editor.onSave = { [weak self] in self?.loadProfile() }
        }
    }
}
