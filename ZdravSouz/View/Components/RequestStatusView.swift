//
//  RequestStatusView.swift
//  ZdravSouz
//
//  Created by Egor Griva on 04.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Показывает загрузку, пустой результат и ошибку с прокручиваемым текстом и действием повтора
final class RequestStatusView: UIView {
    /// Многострочное описание текущего состояния
    private let message = UILabel()
    /// Индикатор фаз loading и saving
    private let spinner: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(frame: .zero)
        if #available(iOS 13.0, *) { indicator.style = .medium }
        indicator.color = .gray
        return indicator
    }()
    /// Настоящая кнопка повтора, сохраняющая естественную ширину подписи
    private let retryButton = PrimaryButton()
    /// Действие повтора. При nil кнопка скрыта
    var onRetry: (() -> Void)?

    /// Создаёт представление статуса программно
    /// - Parameter frame: Начальный размер области статуса
    override init(frame: CGRect) { super.init(frame: frame); configure() }
    /// Создаёт представление статуса из архива UIKit.
    /// - Parameter coder: Декодер представления
    required init?(coder: NSCoder) { super.init(coder: coder); configure() }
    /// Создаёт центрированный стек внутри scroll view, позволяющий прочитать длинную ошибку и дойти до кнопки
    private func configure() {
        backgroundColor = AppTheme.surface
        message.numberOfLines = 0
        message.textAlignment = .center
        message.font = AppTheme.font()
        message.textColor = AppTheme.ink
        message.adjustsFontForContentSizeCategory = true
        retryButton.setTitle(L10n.text("Повторить"), for: .normal)
        retryButton.addTarget(self, action: #selector(retry), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [spinner, message, retryButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        let scroll = UIScrollView()
        let content = UIView()
        addSubview(scroll)
        scroll.addSubview(content)
        content.addSubview(stack)
        [scroll, content, stack].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        let preferredWidth = stack.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -40)
        preferredWidth.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor), scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor), scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            content.heightAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.heightAnchor),
            stack.centerXAnchor.constraint(equalTo: content.centerXAnchor), stack.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            stack.topAnchor.constraint(greaterThanOrEqualTo: content.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: content.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -20),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 600), preferredWidth,
            retryButton.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            message.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        isHidden = true
    }
    /// Согласует видимость статуса, индикатора и действия с фазой запроса
    /// - Parameters:
    ///   - phase: Фаза состояния; idle и loaded скрывают представление
    ///   - text: Описание состояния либо nil для отсутствия текста
    ///   - actionTitle: Подпись действия: обычно «Повторить», для отсутствующего профиля может вести к заполнению
    func render(_ phase: ScreenPhase, message text: String?, actionTitle: String = L10n.text("Повторить")) {
        isHidden = phase == .loaded || phase == .idle
        message.text = text
        if phase.isBusy { spinner.startAnimating() } else { spinner.stopAnimating() }
        retryButton.isHidden = phase.isBusy || onRetry == nil
        retryButton.setTitle(actionTitle, for: .normal)
    }
    /// Вызывает действие владельца экрана; не изменяет фазу самостоятельно
    @objc private func retry() { onRetry?() }
}
