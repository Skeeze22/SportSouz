//
//  ProfileContentView.swift
//  ZdravSouz
//
//  Created by Egor Griva on 02.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Собирает кабинет в одну прокручиваемую колонку без дублирования социальных кнопок
final class ProfileContentView: UIView {
    /// Переносит исходные элементы кабинета в иллюстрацию, карточку профиля и действия
    /// - Parameters:
    ///   - labels: Поля профиля в порядке отображения
    ///   - social: Кнопки в порядке ВКонтакте, Instagram, радио
    ///   - indicator: Индикатор загрузки профиля
    func configure(labels: [UILabel], social: [UIButton], indicator: UIActivityIndicatorView) {
        let actions = subviews.compactMap { $0 as? PrimaryButton }
        let logo = subviews.compactMap { $0 as? UIImageView }.first
        let links = UIStackView(arrangedSubviews: social)
        links.distribution = .fillEqually
        links.spacing = 16
        for (button, title) in zip(social, ["ВКонтакте", "Instagram", "Радио"]) {
            button.removeConstraints(button.constraints)
            button.accessibilityLabel = L10n.text(title)
            let image = UIImageView(image: button.image(for: .normal))
            button.setImage(nil, for: .normal)
            image.contentMode = .scaleAspectFit
            image.isAccessibilityElement = false
            button.addSubview(image)
            image.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                image.centerXAnchor.constraint(equalTo: button.centerXAnchor), image.centerYAnchor.constraint(equalTo: button.centerYAnchor),
                image.widthAnchor.constraint(equalToConstant: 44), image.heightAnchor.constraint(equalToConstant: 44)
            ])
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        }
        var content: [UIView] = []
        if let logo = logo { content.append(ScreenLayout.illustration(logo)) }
        content += [indicator, CardView.containing(labels), links]
        content += actions.reversed()
        ScreenLayout.install(in: self, views: content)
    }
}
