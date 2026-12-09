//
//  TrainingTableViewCell.swift
//  ZdravSouz
//
//  Created by Egor Griva on 05.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Карточка назначения с независимыми действиями открытия задания и инструкции
final class TrainingTableViewCell: UITableViewCell {
    /// Многострочное название упражнения
    @IBOutlet weak var name: UILabel!
    /// Назначенное задание
    @IBOutlet weak var info: UILabel!
    /// Отдельная кнопка инструкции с областью нажатия 44×44 pt
    @IBOutlet weak var inform_full: UIButton!
    /// Карточка, отображающая состояние выполнения цветом
    @IBOutlet weak var background: CardView!
    /// Текстовый статус выполнения, доступный без различения цветов
    private let completionLabel = AppTheme.label("", style: .subheadline)
    /// Действие открытия задания; очищается при повторном использовании ячейки
    private var onOpen: (() -> Void)?
    /// Действие открытия инструкции
    private var onInfo: (() -> Void)?

    /// Строит адаптивную карточку и разделяет доступную активацию задания и инструкции
    override func awakeFromNib() {
        super.awakeFromNib()
        contentView.removeConstraints(contentView.constraints)
        [name, info, inform_full, background].forEach { $0?.removeConstraints($0?.constraints ?? []) }
        name.font = AppTheme.font(.headline)
        info.font = AppTheme.font()
        [name, info].forEach { $0?.numberOfLines = 0; $0?.adjustsFontForContentSizeCategory = true }
        inform_full.setImage(AppIcon.info.image, for: .normal)
        inform_full.tintColor = AppTheme.accent
        inform_full.accessibilityLabel = L10n.text("Инструкция к упражнению")
        inform_full.addTarget(self, action: #selector(showInfo), for: .touchUpInside)
        inform_full.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            inform_full.widthAnchor.constraint(equalToConstant: AppTheme.minimumHitSize),
            inform_full.heightAnchor.constraint(equalToConstant: AppTheme.minimumHitSize)
        ])
        let text = TrainingSummaryView(arrangedSubviews: [name, info, completionLabel])
        text.axis = .vertical
        text.spacing = 8
        let row = UIStackView(arrangedSubviews: [text, inform_full])
        row.alignment = .top
        row.spacing = 8
        background.clipsToBounds = false
        background.addSubview(row)
        row.translatesAutoresizingMaskIntoConstraints = false
        background.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            background.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            background.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            background.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            row.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -12),
            row.topAnchor.constraint(equalTo: background.topAnchor, constant: 16),
            row.bottomAnchor.constraint(equalTo: background.bottomAnchor, constant: -16)
        ])
        backgroundColor = AppTheme.canvas
        contentView.backgroundColor = AppTheme.canvas
        // Содержимое строки озвучивается вместе
        text.isAccessibilityElement = true
        text.accessibilityTraits = .button
        text.onActivate = { [weak self] in self?.onOpen?() }
        text.accessibilityHint = L10n.text("Открыть задание и комментарий")
        text.accessibilityIdentifier = "trainingSummary"
        accessibilityElements = [text, inform_full as Any]
    }
    /// Отображает назначение и заменяет обработчики предыдущего использования
    /// - Parameters:
    ///   - item: Назначение с нормализованным комментарием
    ///   - onOpen: Открытие задания и комментария при доступной активации основной области
    ///   - onInfo: Открытие инструкции по отдельной кнопке
    func configure(_ item: ScheduledExercise, onOpen: @escaping () -> Void, onInfo: @escaping () -> Void) {
        name.text = item.exercise.name
        info.text = item.assignment
        completionLabel.text = L10n.text(item.isCompleted ? "✓ Выполнено" : "Ещё не выполнено")
        background.isCompleted = item.isCompleted
        if let stack = name.superview {
            stack.accessibilityLabel = [name.text, info.text, completionLabel.text].compactMap { $0 }.joined(separator: ". ")
        }
        inform_full.accessibilityLabel = L10n.format("Инструкция: %@", item.exercise.name)
        self.onOpen = onOpen
        self.onInfo = onInfo
    }
    /// Очищает текст, доступные подписи, цвет выполнения и callbacks старого назначения
    override func prepareForReuse() {
        super.prepareForReuse()
        name.text = nil
        info.text = nil
        completionLabel.text = nil
        name.superview?.accessibilityLabel = nil
        background.isCompleted = false
        onInfo = nil
        onOpen = nil
    }
    /// Вызывает обработчик инструкции текущего назначения
    @objc private func showInfo() { onInfo?() }
}

/// Добавляет стеку текста явную активацию VoiceOver, которой нет у обычного UIView
private final class TrainingSummaryView: UIStackView {
    /// Обработчик доступного открытия текущего задания
    var onActivate: (() -> Void)?
    /// Передаёт доступную активацию владельцу строки
    ///
    /// - Returns: true, если обработчик есть и вызван
    override func accessibilityActivate() -> Bool {
        guard let onActivate = onActivate else { return false }
        onActivate()
        return true
    }
}
