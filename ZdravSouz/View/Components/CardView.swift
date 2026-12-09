//
//  CardView.swift
//  ZdravSouz
//
//  Created by Egor Griva on 25.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Программный фон карточки со скруглением и пересчитываемой тенью
final class CardView: UIView {
    /// Переключает только цвет карточки
    var isCompleted = false { didSet { backgroundColor = isCompleted ? AppTheme.completed : AppTheme.surface } }
    /// Создаёт оформленную карточку программно
    /// - Parameter frame: Начальная геометрия карточки
    override init(frame: CGRect) { super.init(frame: frame); configure() }
    /// Восстанавливает карточку из storyboard
    /// - Parameter coder: Декодер архива UIKit
    required init?(coder: NSCoder) { super.init(coder: coder); configure() }
    /// Устанавливает фон, границу и тень; содержимое остаётся отдельными доступными элементами
    private func configure() {
        backgroundColor = AppTheme.surface
        layer.cornerRadius = AppTheme.radius
        layer.borderColor = AppTheme.border.cgColor
        layer.borderWidth = 0.5
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 4
        layer.shadowOpacity = 0.10
        isAccessibilityElement = false
    }
    /// Согласует shadowPath с текущими bounds после изменения размера
    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }
    /// Помещает существующие элементы в вертикальный стек с отступами карточки
    /// Удаляет их фиксированные ограничения размеров, мешающие адаптивной высоте
    /// - Parameter views: Элементы в порядке отображения
    /// - Returns: Новая карточка, владеющая переданным содержимым
    static func containing(_ views: [UIView]) -> CardView {
        views.forEach { view in
            if view is UILabel { view.removeConstraints(view.constraints) }
            else { view.removeConstraints(view.constraints.filter { $0.secondItem == nil && $0.relation == .equal }) }
        }
        let card = CardView()
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 12
        card.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16)
        ])
        return card
    }
}
