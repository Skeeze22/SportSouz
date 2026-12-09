//
//  AppTheme.swift
//  ZdravSouz
//
//  Created by Egor Griva on 23.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Роли оформления архивного приложения со светлой палитрой из Info.plist.
enum AppTheme {
    /// Основной цвет активного действия и выделения
    static let accent = UIColor(red: 0.73, green: 0.10, blue: 0.19, alpha: 1)
    /// Цвет кнопки во время нажатия
    static let pressed = UIColor(red: 0.55, green: 0.06, blue: 0.13, alpha: 1)
    /// Цвет недоступного действия
    static let disabled = UIColor(white: 0.65, alpha: 1)
    /// Фон прокручиваемого экрана
    static let canvas = UIColor(white: 0.97, alpha: 1)
    /// Фон карточки, поля ввода и статуса
    static let surface = UIColor.white
    /// Основной цвет текста
    static let ink = UIColor(white: 0.12, alpha: 1)
    /// Цвет второстепенных подписей и границ выбора
    static let secondary = UIColor(white: 0.36, alpha: 1)
    /// Светлая граница полей и карточек
    static let border = UIColor(white: 0.82, alpha: 1)
    /// Фон карточки выполненной тренировки
    static let completed = UIColor(red: 1, green: 0.94, blue: 0.72, alpha: 1)
    /// Общий радиус скругления в пунктах
    static let radius: CGFloat = 10
    /// Основной промежуток между элементами в пунктах
    static let spacing: CGFloat = 16
    /// Минимальная высота основного действия и сторона кнопки info: 44 pt
    static let minimumHitSize: CGFloat = 44
    /// Получает системный шрифт заданной роли
    /// - Parameters:
    ///   - style: Системная текстовая роль
    ///   - traits: Окружение конкретного экрана либо nil для текущего системного окружения
    /// - Returns: Шрифт, масштабированный для указанной категории текста
    static func font(_ style: UIFont.TextStyle = .body, compatibleWith traits: UITraitCollection? = nil) -> UIFont { .preferredFont(forTextStyle: style, compatibleWith: traits) }
    /// Создаёт многострочную локализованную подпись с поддержкой Dynamic Type
    /// - Parameters:
    ///   - text: Исходный ключ отображаемого текста
    ///   - style: Системная текстовая роль
    /// - Returns: Новая подпись с основным цветом текста.
    static func label(_ text: String, style: UIFont.TextStyle = .body) -> UILabel {
        let label = UILabel()
        label.text = L10n.text(text)
        label.font = font(style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = ink
        label.numberOfLines = 0
        return label
    }
    /// Рекурсивно оформляет storyboard-подписи, поля, текстовые области
    /// UIButton пропускается, потому что собственным оформлением владеет компонент кнопки
    /// - Parameter view: Корень дерева, к которому применяется тема
    static func apply(to view: UIView) {
        view.tintColor = accent
        if view is UIButton { return }
        if let label = view as? UILabel {
            label.text = label.text.map(L10n.text)
            label.font = font(label.font.pointSize >= 23 ? .title2 : .body)
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
            label.textColor = ink
        } else if let field = view as? UITextField {
            field.font = font(compatibleWith: view.traitCollection)
            field.adjustsFontForContentSizeCategory = true
            field.adjustsFontSizeToFitWidth = false
            field.placeholder = field.placeholder.map { L10n.text($0.trimmingCharacters(in: .whitespaces)) }
            field.accessibilityLabel = field.placeholder
        } else if let text = view as? UITextView {
            text.font = font(compatibleWith: view.traitCollection)
            text.adjustsFontForContentSizeCategory = true
        }
        if let bar = view as? UINavigationBar {
            bar.barTintColor = surface
            bar.titleTextAttributes = [.font: font(.headline), .foregroundColor: ink]
            bar.items?.forEach { item in
                item.title = item.title.map(L10n.text)
                (item.leftBarButtonItems ?? []).forEach { button in
                    button.title = button.title.map(L10n.text)
                    button.accessibilityLabel = button.title ?? L10n.text("Назад")
                }
            }
        }
        view.subviews.forEach { apply(to: $0) }
    }

    /// Обновляет только шрифты ввода, сохраняя текст, выбор и состояние валидации
    /// У полей отключается уменьшение шрифта по ширине, чтобы длинное значение не отменяло выбор Dynamic Type
    /// - Parameters:
    ///   - view: Корень обхода полей и UITextView.
    ///   - traits: Окружение экрана, чью категорию текста должны принять поля.
    static func updateTextInputFonts(in view: UIView, traits: UITraitCollection) {
        if let field = view as? UITextField {
            field.adjustsFontSizeToFitWidth = false
            field.font = font(compatibleWith: traits)
        }
        if let text = view as? UITextView { text.font = font(compatibleWith: traits) }
        view.subviews.forEach { updateTextInputFonts(in: $0, traits: traits) }
    }
}
/// Стандартные действия с SF Symbols и рисуемым fallback
enum AppIcon {
    case back, next, info
    /// Шаблонное изображение действия
    var image: UIImage {
        if #available(iOS 13.0, *) {
            let name: String
            switch self { case .back: name = "chevron.left"; case .next: name = "chevron.right"; case .info: name = "info.circle" }
            if let image = UIImage(systemName: name) { return image }
        }
        // Векторный вариант для iOS 12
        return UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24)).image { _ in
            UIColor.black.setStroke()
            let path = UIBezierPath()
            path.lineWidth = 2
            path.lineCapStyle = .round
            switch self {
            case .back, .next:
                let left = self == .back
                path.move(to: CGPoint(x: left ? 15 : 9, y: 4))
                path.addLine(to: CGPoint(x: left ? 7 : 17, y: 12))
                path.addLine(to: CGPoint(x: left ? 15 : 9, y: 20))
            case .info:
                path.append(UIBezierPath(ovalIn: CGRect(x: 2, y: 2, width: 20, height: 20)))
                path.move(to: CGPoint(x: 12, y: 11)); path.addLine(to: CGPoint(x: 12, y: 17))
                path.move(to: CGPoint(x: 12, y: 7)); path.addLine(to: CGPoint(x: 12, y: 7.5))
            }
            path.stroke()
        }.withRenderingMode(.alwaysTemplate)
    }
}
