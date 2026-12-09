//
//  ProfileFormView.swift
//  ZdravSouz
//
//  Created by Egor Griva on 01.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Общее представление регистрации и редактирования: отображает и читает поля, не проверяя и не сохраняя профиль
final class ProfileFormView: UIView {
    /// Поле имени, переданное владельцем формы
    private weak var nameField: UITextField?
    /// Поле даты рождения с системным picker вместо клавиатуры
    private weak var dateField: UITextField?
    /// Поле электронной почты
    private weak var emailField: UITextField?
    /// Поле сведений о здоровье
    private weak var healthField: UITextField?
    /// Контрол выбора мужского пола
    private weak var male: Checkbox?
    /// Контрол выбора женского пола
    private weak var female: Checkbox?
    /// Выбор существующей даты рождения не позже текущего момента
    private let picker = UIDatePicker()
    /// Сообщает контроллеру выбор пола пользователем
    var onGenderChanged: ((Gender) -> Void)?
    /// Связывает исходные storyboard-элементы и строит адаптивную форму с выбором даты
    /// - Parameters:
    ///   - name: Поле имени
    ///   - date: Поле даты рождения
    ///   - email: Поле электронной почты
    ///   - health: Поле сведений о здоровье
    ///   - male: Checkbox мужского пола
    ///   - female: Checkbox женского пола
    ///   - warning: Подпись ошибок и состояния запроса
    ///   - save: Кнопка сохранения с подключённым действием контроллера
    /// - Note: Вызывать один раз при загрузке формы; ссылки на поля хранятся слабо
    func bind(name: UITextField, date: UITextField, email: UITextField, health: UITextField,
              male: Checkbox, female: Checkbox, warning: UILabel, save: UIButton) {
        nameField = name; dateField = date; emailField = email; healthField = health
        self.male = male; self.female = female
        male.accessibilityLabel = L10n.text("Мужчина")
        female.accessibilityLabel = L10n.text("Женщина")
        var content: [UIView] = [ScreenLayout.field(name), ScreenLayout.field(date), ScreenLayout.field(email)]
        content += [AppTheme.label("Пол", style: .headline), genderRow(male, title: L10n.text("Мужчина")), genderRow(female, title: L10n.text("Женщина")),
                    ScreenLayout.field(health), warning, save]
        ScreenLayout.install(in: self, views: content)
        for checkbox in [male, female] {
            checkbox.uncheckedBorderColor = AppTheme.secondary
            checkbox.checkedBorderColor = AppTheme.accent
            checkbox.checkboxFillColor = AppTheme.surface
            checkbox.borderLineWidth = 2
            checkbox.borderCornerRadius = 5
            checkbox.borderStyle = .circle
            checkbox.checkmarkColor = AppTheme.accent
            checkbox.checkmarkStyle = .circle
            checkbox.checkmarkSize = 0.45
        }
        male.addTarget(self, action: #selector(selectMale), for: .valueChanged)
        female.addTarget(self, action: #selector(selectFemale), for: .valueChanged)
        picker.calendar = AppCalendar.current
        picker.datePickerMode = .date
        picker.maximumDate = Date()
        if #available(iOS 13.4, *) { picker.preferredDatePickerStyle = .wheels }
        date.inputView = picker
        let toolbar = UIToolbar()
        toolbar.sizeToFit()
        toolbar.setItems([UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(finishDate))], animated: false)
        date.inputAccessoryView = toolbar
    }
    /// Создаёт строку выбора с доступным именем на самом Checkbox
    /// - Parameters:
    ///   - checkbox: Контрол выбора с фиксированной областью 44×44 pt
    ///   - title: Видимая подпись варианта
    /// - Returns: Горизонтальный стек Checkbox и многострочной подписи
    private func genderRow(_ checkbox: Checkbox, title: String) -> UIStackView {
        checkbox.removeConstraints(checkbox.constraints)
        checkbox.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([checkbox.widthAnchor.constraint(equalToConstant: 44), checkbox.heightAnchor.constraint(equalToConstant: 44)])
        let label = AppTheme.label(title)
        label.isAccessibilityElement = false
        let row = UIStackView(arrangedSubviews: [checkbox, label])
        row.spacing = 12
        row.alignment = .center
        return row
    }
    /// Заполняет поля и выбор пола без отправки событий пользователю
    /// Дата picker обновляется только при корректной дате не из будущего
    /// - Parameter draft: Значения для отображения
    func render(_ draft: ProfileDraft) {
        nameField?.text = draft.name
        dateField?.text = draft.birthDateText
        emailField?.text = draft.email
        healthField?.text = draft.health
        renderGender(draft.gender)
        if let value = BirthDateCodec.parse(draft.birthDateText), value <= Date() { picker.date = value }
    }

    /// Снимает значения полей, не нормализуя и не проверяя ввод
    /// - Parameter gender: Пол из черновика контроллера, обновляемый через onGenderChanged
    /// - Returns: Непроверенный черновик для ProfileValidator
    func read(gender: Gender?) -> ProfileDraft {
        var draft = ProfileDraft()
        draft.name = nameField?.text ?? ""
        draft.birthDateText = dateField?.text ?? ""
        draft.email = emailField?.text ?? ""
        draft.health = healthField?.text ?? ""
        draft.gender = gender
        return draft
    }

    /// Одновременно меняет доступность всех полей и обоих Checkbox
    /// - Parameter enabled: true разрешает ввод, false блокирует форму во время запроса
    func setEnabled(_ enabled: Bool) {
        [nameField, dateField, emailField, healthField].forEach { $0?.isEnabled = enabled }
        male?.isEnabled = enabled
        female?.isEnabled = enabled
    }

    /// Отображает взаимоисключающий выбор без вызова onGenderChanged
    /// - Parameter gender: Выбранный пол либо nil, снимающий оба выбора
    private func renderGender(_ gender: Gender?) {
        male?.isChecked = gender == .male
        female?.isChecked = gender == .female
    }
    /// Выбирает мужской пол и сообщает новое значение контроллеру
    @objc private func selectMale() { renderGender(.male); onGenderChanged?(.male) }
    /// Выбирает женский пол и сообщает новое значение контроллеру
    @objc private func selectFemale() { renderGender(.female); onGenderChanged?(.female) }
    /// Переносит выбранную дату в поле в формате дд.мм.гггг и завершает ввод
    @objc private func finishDate() {
        picker.maximumDate = Date()
        dateField?.text = BirthDateCodec.format(picker.date)
        endEditing(true)
    }
}
