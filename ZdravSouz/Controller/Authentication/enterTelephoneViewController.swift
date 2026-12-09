//
//  enterTelephoneViewController.swift
//  ZdravSouz
//
//  Created by Egor Griva on 29.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Проверяет номер, запрашивает SMS-контекст и передаёт его экрану кода
class enterTelephoneViewController: AppViewController, UITextFieldDelegate {
    /// Возврат, недоступный во время отправки запроса
    @IBOutlet weak var backButtonOutlet: UIBarButtonItem!
    /// Описание отправки или локальной/сетевой ошибки
    @IBOutlet weak var warningLabel: UILabel!
    /// Действие проверки номера и запроса SMS
    @IBOutlet weak var enterButton: UIButton!
    /// Поле номера до нормализации PhoneNumberValidator
    @IBOutlet weak var enterTelephoneTextField: UITextField!
    /// Принятый контекст SMS для следующего экрана; очищается при новом запросе
    private var verification: PhoneVerification?
    /// Состояние отправки, защищающее от повторных и поздних ответов
    private let request = RequestState<PhoneVerification>()

    /// Назначает делегат ввода и связывает состояние запроса с отображением
    override func viewDidLoad() {
        super.viewDidLoad()
        enterTelephoneTextField.delegate = self
        warningLabel.numberOfLines = 0
        warningLabel.textColor = AppTheme.accent
        request.onChange = { [weak self] in self?.renderState() }
        renderState()
    }
    /// Нормализует номер, завершает ввод и начинает одно поколение запроса SMS; ошибки остаются на этом экране
    /// - Parameter sender: Инициатор действия UIKit; значение не используется
    @IBAction func enterButtonAction(_ sender: Any) {
        guard !request.isBusy else { return }
        do {
            let phone = try PhoneNumberValidator().normalize(enterTelephoneTextField.text ?? "")
            view.endEditing(true)
            verification = nil
            let token = request.begin()
            services.authentication.requestCode(phoneNumber: phone) { [weak self] result in
                self?.request.finish(token, result)
            }
        } catch { request.fail(error) }
    }
    /// Согласует блокировку ввода и действий; выполняет переход к коду только после успешного ответа
    private func renderState() {
        backButtonOutlet.isEnabled = !request.isBusy
        enterTelephoneTextField.isEnabled = !request.isBusy
        enterButton.isEnabled = !request.isBusy
        enterButton.showLoading(request.isBusy)
        warningLabel.text = request.error?.localizedDescription ?? (request.isBusy ? L10n.text("Отправляем код…") : nil)
        warningLabel.isHidden = warningLabel.text == nil
        if request.phase == .loaded, let value = request.value {
            verification = value
            performSegue(withIdentifier: "verifyPhone", sender: nil)
        }
    }
    /// Передаёт принятый SMS-контекст экрану подтверждения и внедряет общие сервисы
    /// - Parameters:
    ///   - segue: Подготавливаемый переход UIKit.
    ///   - sender: Контекст перехода; значение используется только при необходимости передать модель
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        (segue.destination as? enterCodeViewController)?.verification = verification
    }
    /// Сбрасывает ожидание и закрывает экран, если отправка SMS не выполняется
    /// - Parameter sender: Инициатор действия UIKit; значение не используется
    @IBAction func backButton(_ sender: Any) {
        guard !request.isBusy else { return }
        request.reset()
        view.endEditing(true)
        dismiss(animated: true)
    }
    /// Завершает ввод по Return
    /// - Parameter textField: Поле, получившее Return
    /// - Returns: false, поскольку стандартное поведение заменено закрытием ввода
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { view.endEditing(true); return false }
}
