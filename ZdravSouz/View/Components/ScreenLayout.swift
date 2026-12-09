//
//  ScreenLayout.swift
//  ZdravSouz
//
//  Created by Egor Griva on 03.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Управляет отступами клавиатуры и видимостью активного поля, включая плавающую клавиатуру и интерактивное скрытие
final class KeyboardScrollView: UIScrollView {
    /// Токен наблюдения за рамкой клавиатуры, удаляется при освобождении scroll view
    private var observer: NSObjectProtocol?
    /// Создаёт прокрутку и включает наблюдение за клавиатурой
    /// - Parameter frame: Начальный размер области прокрутки
    override init(frame: CGRect) { super.init(frame: frame); configure() }
    /// Восстанавливает прокрутку и включает наблюдение за клавиатурой
    /// - Parameter coder: Декодер архива UIKit
    required init?(coder: NSCoder) { super.init(coder: coder); configure() }
    // Подписывается на изменение рамки клавиатуры и освобождает область активного ввода
    // Форма без фокуса снимает свой отступ
    private func configure() {
        keyboardDismissMode = .interactive
        alwaysBounceVertical = true
        observer = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification, object: nil, queue: .main) { [weak self] note in
            guard let self = self, let window = self.window,
                  let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let localFrame = self.convert(window.convert(frame, from: nil), from: window)
            let intersection = self.bounds.intersection(localFrame)
            guard let focused = self.descendantFirstResponder else {
                self.setKeyboardInset(0)
                return
            }
            let overlap = !intersection.isNull && localFrame.maxY >= self.bounds.maxY - 1 ? max(0, intersection.height - self.safeAreaInsets.bottom) : 0
            self.setKeyboardInset(overlap)
            var inputRect = focused.bounds
            // Длинный комментарий может быть выше свободной области, показываем позицию ввода
            if let text = focused as? UITextView, let selection = text.selectedTextRange {
                inputRect = text.caretRect(for: selection.end)
            }
            let focusedRect = focused.convert(inputRect.insetBy(dx: 0, dy: -20), to: self)
            if overlap > 0 || intersection.isNull {
                self.scrollRectToVisible(focusedRect, animated: true)
            } else if focusedRect.intersects(localFrame) {
                // Переносим ввод в свободную область, добавляя только необходимый запас прокрутки
                let fitsAbove = localFrame.minY - self.bounds.minY - self.adjustedContentInset.top >= focusedRect.height
                let belowOffset = self.contentOffset.y + focusedRect.minY - localFrame.maxY
                let targetY = fitsAbove || belowOffset < -self.adjustedContentInset.top
                    ? self.contentOffset.y + focusedRect.maxY - localFrame.minY
                    : belowOffset
                self.setKeyboardInset(max(0, targetY + self.bounds.height - self.contentSize.height - self.safeAreaInsets.bottom))
                self.setContentOffset(CGPoint(x: self.contentOffset.x, y: max(-self.adjustedContentInset.top, targetY)), animated: true)
            }
        }
    }
    /// Применяет одинаковый нижний отступ содержимому и индикатору прокрутки
    ///
    /// - Parameter value: Необходимая дополнительная высота в пунктах
    private func setKeyboardInset(_ value: CGFloat) {
        contentInset.bottom = value
        if #available(iOS 13.0, *) { verticalScrollIndicatorInsets.bottom = value }
        else { scrollIndicatorInsets = UIEdgeInsets(top: 0, left: 0, bottom: value, right: 0) }
    }
    // Удаляет наблюдателя клавиатуры, чтобы освобождённая форма не получала уведомления
    deinit { if let observer = observer { NotificationCenter.default.removeObserver(observer) } }
}

extension UIView {
    // Первый активный responder в текущем поддереве, nil, если ни один дочерний элемент не имеет фокуса
    fileprivate var descendantFirstResponder: UIView? {
        if isFirstResponder { return self }
        return subviews.lazy.compactMap { $0.descendantFirstResponder }.first
    }
}

/// Строит адаптивную вертикальную компоновку
enum ScreenLayout {
    /// Заменяет прежнюю фиксированную разметку прокручиваемым стеком под существующим navigation bar
    /// Сохраняет системные ограничения safe area и ограничивает ширину содержимого на планшете
    /// - Parameters:
    ///   - root: Корневое представление экрана.
    ///   - views: Существующие элементы в порядке нового стека; перемещаются в созданное содержимое
    /// - Returns: Установленный KeyboardScrollView для управления прокруткой
    @discardableResult static func install(in root: UIView, views: [UIView]) -> KeyboardScrollView {
        for view in views where view is UILabel || view is UIButton || view is UIActivityIndicatorView { view.removeConstraints(view.constraints) }
        for view in views where view is UITextView {
            view.removeConstraints(view.constraints.filter { $0.secondItem == nil && $0.relation == .equal })
        }
        let header = root.subviews.first { $0 is UINavigationBar }
        let originalChildren = root.subviews
        // Сохраняем системные ограничения safe area: без них UIKit теряет размер этой области
        root.removeConstraints(root.constraints.filter { constraint in
            originalChildren.contains { $0 === constraint.firstItem as? UIView || $0 === constraint.secondItem as? UIView }
        })
        root.subviews.filter { $0 !== header }.forEach { $0.removeFromSuperview() }
        root.backgroundColor = AppTheme.canvas
        let scroll = KeyboardScrollView()
        root.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        if let header = header {
            header.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                header.topAnchor.constraint(equalTo: root.safeAreaLayoutGuide.topAnchor),
                header.leadingAnchor.constraint(equalTo: root.leadingAnchor), header.trailingAnchor.constraint(equalTo: root.trailingAnchor),
                header.heightAnchor.constraint(equalToConstant: 48), scroll.topAnchor.constraint(equalTo: header.bottomAnchor)
            ])
        } else { scroll.topAnchor.constraint(equalTo: root.safeAreaLayoutGuide.topAnchor).isActive = true }
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = AppTheme.spacing
        let content = UIView()
        scroll.addSubview(content)
        content.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let preferredWidth = stack.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -40)
        preferredWidth.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: root.safeAreaLayoutGuide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: content.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -20),
            stack.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 600), preferredWidth
        ])
        return scroll
    }

    /// Оформляет поле и добавляет постоянную подпись из его placeholder
    /// Фиксированная высота заменяется минимальной, чтобы крупный шрифт не обрезался
    /// - Parameter field: Существующее поле, которое нужно переместить в адаптивную форму
    /// - Returns: Вертикальный стек подписи и поля; доступное имя принадлежит самому полю
    static func field(_ field: UITextField) -> UIStackView {
        field.removeConstraints(field.constraints)
        field.font = AppTheme.font(compatibleWith: field.traitCollection)
        field.adjustsFontForContentSizeCategory = true
        field.placeholder = field.placeholder.map { L10n.text($0.trimmingCharacters(in: .whitespaces)) }
        field.accessibilityLabel = field.placeholder
        field.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        let label = AppTheme.label(field.placeholder ?? "", style: .subheadline)
        label.isAccessibilityElement = false // Поле уже озвучивает это имя.
        let stack = UIStackView(arrangedSubviews: [label, field])
        stack.axis = .vertical
        stack.spacing = 8
        return stack
    }

    /// Помещает декоративное изображение в центрированный контейнер с сохранением пропорций
    /// - Parameter image: Исходное изображение; будет перемещено из прежнего родителя
    /// - Returns: Контейнер иллюстрации высотой 120 pt
    static func illustration(_ image: UIImageView) -> UIView {
        image.removeConstraints(image.constraints)
        image.contentMode = .scaleAspectFit
        image.isAccessibilityElement = false
        let holder = UIView()
        holder.addSubview(image)
        image.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            image.topAnchor.constraint(equalTo: holder.topAnchor), image.bottomAnchor.constraint(equalTo: holder.bottomAnchor),
            image.centerXAnchor.constraint(equalTo: holder.centerXAnchor), image.widthAnchor.constraint(lessThanOrEqualTo: holder.widthAnchor),
            image.widthAnchor.constraint(equalTo: image.heightAnchor), image.heightAnchor.constraint(equalToConstant: 120)
        ])
        return holder
    }
}

/// Общая адаптивная компоновка приветствия, телефона и SMS-кода
final class AuthContentView: UIView {
    /// Собирает иллюстрацию, подписи, поля и основные действия исходной storyboard-разметки
    /// - Note: Вызывать один раз при загрузке исходного представления
    func configure() {
        let original = subviews
        /// Находит декоративные UIImageView, не заходя во внутренности системных контролов
        /// - Parameter view: Корень поиска иллюстрации
        /// - Returns: Изображения исходного содержимого в порядке обхода
        func images(in view: UIView) -> [UIImageView] {
            // Индикатор UIButton тоже содержит внутренние представления изображений
            // В область иллюстрации переносится только исходная графика storyboard
            if view is UIControl || view is UIActivityIndicatorView || view is UINavigationBar { return [] }
            if let image = view as? UIImageView { return [image] }
            return view.subviews.flatMap { images(in: $0) }
        }
        /// Собирает подписи из исходных вложенных стеков
        /// - Parameter view: Корень поиска подписей
        /// - Returns: Подписи в порядке обхода для переноса в новый стек
        func labels(in view: UIView) -> [UILabel] {
            if let label = view as? UILabel { return [label] }
            return view.subviews.flatMap { labels(in: $0) }
        }
        var content: [UIView] = []
        if let logo = original.flatMap({ images(in: $0) }).first { content.append(ScreenLayout.illustration(logo)) }
        content += original.filter { $0 is UIStackView }.flatMap { labels(in: $0) }
        content += original.compactMap { $0 as? UITextField }.map { ScreenLayout.field($0) }
        content += original.compactMap { $0 as? UILabel }
        content += original.compactMap { $0 as? PrimaryButton }
        ScreenLayout.install(in: self, views: content)
    }
}
