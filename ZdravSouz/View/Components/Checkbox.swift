//
//  Checkbox.swift
//  ZdravSouz
//
//  Created by Egor Griva on 26.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import Foundation
import UIKit

/// Рисуемый контрол выбора без анимации с событиями valueChanged и доступной активацией
public class Checkbox: UIControl {
    
    // MARK: - Типы
    
    /// Форма внутренней отметки выбранного состояния
    public enum CheckmarkStyle {
        /// Заполненный квадрат
        case square
        /// Заполненный круг
        case circle
        /// Крестообразная отметка
        case cross
        /// Галочка
        case tick
    }
    
    /// Форма внешней границы области выбора
    public enum BorderStyle {
        /// Прямоугольная граница с настраиваемым скруглением
        case square
        /// Круглая граница
        case circle
    }
    
    // MARK: - Свойства
    /// Форма отметки при isChecked == true; по умолчанию square
    public var checkmarkStyle: CheckmarkStyle = .square
    /// Форма внешней границы; по умолчанию square
    public var borderStyle: BorderStyle = .square
    /// Толщина границы в пунктах, по умолчанию 2. Для окружности используется половина значения для визуального согласования толщины
    public var borderLineWidth: CGFloat = 2
    /// Доля области рисования, занимаемая отметкой
    public var checkmarkSize: CGFloat = 0.5
    /// Цвет границы без выбора; при создании принимает текущий tintColor
    public var uncheckedBorderColor: UIColor!
    /// Цвет границы выбранного состояния
    public var checkedBorderColor: UIColor!
    /// Цвет внутренней отметки
    public var checkmarkColor: UIColor!

    /// Цвет внутренней заливки
    public var checkboxFillColor: UIColor = .clear
    /// Радиус скругления в пунктах только для квадратной границы
    public var borderCornerRadius: CGFloat = 0.0
    
    /// Расширение области нажатия наружу с каждой стороны в пунктах
    public var increasedTouchRadius: CGFloat = 5
    
    /// Дополнительный callback пользовательской активации с новым isChecked
    public var valueChanged: ((_ isChecked: Bool) -> Void)?
    
    /// Выбран ли контрол
    public var isChecked: Bool = false {
        didSet { updateAccessibility(); setNeedsDisplay() }
    }

    /// Доступность активации
    public override var isEnabled: Bool {
        didSet { alpha = isEnabled ? 1 : 0.45; updateAccessibility() }
    }

    /// Согласует доступное значение
    private func updateAccessibility() {
        isAccessibilityElement = true
        accessibilityTraits = isChecked ? [.button, .selected] : .button
        if !isEnabled { accessibilityTraits.insert(.notEnabled) }
        accessibilityValue = L10n.text(isChecked ? "Выбрано" : "Не выбрано")
    }

    /// Переключает выбор через общий путь пользовательской активации
    /// - Returns: true после переключения, false для отключённого контрола
    public override func accessibilityActivate() -> Bool {
        guard isEnabled else { return false }
        toggleSelection()
        return true
    }
    
    /// Разрешает лёгкий тактильный отклик при пользовательской активации по умолчанию true
    public var useHapticFeedback: Bool = true
    
    /// Генератор тактильного отклика, подготавливаемый при создании контрола
    private var feedbackGenerator: UIImpactFeedbackGenerator?
    
    // MARK: - Создание
    /// Создаёт контрол программно с исходными цветами и обработчиком касания
    /// - Parameter frame: Начальная геометрия контрола
    public override init(frame: CGRect) {
        super.init(frame: frame)
        setupDefaults()
    }
    
    /// Восстанавливает контрол из архива и устанавливает общие значения
    /// - Parameter aDecoder: Декодер представления UIKit
    public required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setupDefaults()
    }
    
    /// Настраивает доступность, исходные цвета, жест касания и генератор обратной связи
    private func setupDefaults() {
        updateAccessibility()
        backgroundColor = UIColor.init(white: 1, alpha: 0)
        uncheckedBorderColor = tintColor
        checkedBorderColor = tintColor
        checkmarkColor = tintColor
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTapGesture(recognizer:)))
        addGestureRecognizer(tapGesture)
        
        if useHapticFeedback {
            feedbackGenerator = UIImpactFeedbackGenerator(style: .light)
            feedbackGenerator?.prepare()
        }
    }
    
    /// Рисует границу и, при наличии выбора, внутреннюю отметку
    /// - Parameter rect: Область рисования, переданная UIKit
    override public func draw(_ rect: CGRect) {
        drawBorder(shape: borderStyle, in: rect)
        if isChecked {
            drawCheckmark(style: checkmarkStyle, in: rect)
        }
    }
    
    // MARK: - Границы
    /// Вписывает границу с учётом толщины и выбирает способ рисования
    /// - Parameters:
    ///   - shape: Квадратная или круглая форма
    ///   - rect: Исходная область рисования
    private func drawBorder(shape: BorderStyle, in rect: CGRect) {
        let adjustedRect = CGRect(x: borderLineWidth/2,
                                  y: borderLineWidth/2,
                                  width: rect.width-borderLineWidth,
                                  height: rect.height-borderLineWidth)
        
        switch shape {
        case .circle:
            circleBorder(rect: adjustedRect)
        case .square:
            squareBorder(rect: adjustedRect)
        }
    }
    
    /// Рисует прямоугольную границу и заливку с текущим цветом выбора
    /// - Parameter rect: Область, уже уменьшенная с учётом толщины границы
    private func squareBorder(rect: CGRect) {
        let rectanglePath = UIBezierPath(roundedRect: rect, cornerRadius: borderCornerRadius)
        
        if isChecked {
            checkedBorderColor.setStroke()
        } else {
            uncheckedBorderColor.setStroke()
        }
        
        rectanglePath.lineWidth = borderLineWidth
        rectanglePath.stroke()
        checkboxFillColor.setFill()
        rectanglePath.fill()
    }
    
    /// Рисует овальную границу и заливку с визуально уменьшенной толщиной линии
    /// - Parameter rect: Область овала внутри контрола
    private func circleBorder(rect: CGRect) {
        let ovalPath = UIBezierPath(ovalIn: rect)
        
        if isChecked {
            checkedBorderColor.setStroke()
        } else {
            uncheckedBorderColor.setStroke()
        }
        
        ovalPath.lineWidth = borderLineWidth / 2
        ovalPath.stroke()
        checkboxFillColor.setFill()
        ovalPath.fill()
    }
    
    // MARK: - Отметки
    /// Вписывает отметку по checkmarkSize и вызывает рисование выбранной формы
    /// - Parameters:
    ///   - style: Форма отметки выбранного состояния
    ///   - rect: Полная область рисования контрола
    private func drawCheckmark(style: CheckmarkStyle, in rect: CGRect) {
        let adjustedRect = checkmarkRect(in: rect)
        switch checkmarkStyle {
        case .square:
            squareCheckmark(rect: adjustedRect)
        case .circle:
            circleCheckmark(rect: adjustedRect)
        case .cross:
            crossCheckmark(rect: adjustedRect)
        case .tick:
            tickCheckmark(rect: adjustedRect)
        }
    }
    
    /// Рисует круглую отметку
    /// - Parameter rect: Вписанная область отметки
    private func circleCheckmark(rect: CGRect) {
        let ovalPath = UIBezierPath(ovalIn: rect)
        checkmarkColor.setFill()
        ovalPath.fill()
    }
    
    /// Рисует квадратную отметку
    /// - Parameter rect: Вписанная область отметки
    private func squareCheckmark(rect: CGRect) {
        let path = UIBezierPath(rect: rect)
        checkmarkColor.setFill()
        path.fill()
    }
    
    /// Рисует крестообразную отметку
    /// - Parameter rect: Вписанная область отметки
    private func crossCheckmark(rect: CGRect) {
        let bezier4Path = UIBezierPath()
        bezier4Path.move(to: CGPoint(x: rect.minX + 0.06250 * rect.width, y: rect.minY + 0.06452 * rect.height))
        bezier4Path.addLine(to: CGPoint(x: rect.minX + 0.93750 * rect.width, y: rect.minY + 0.93548 * rect.height))
        bezier4Path.move(to: CGPoint(x: rect.minX + 0.93750 * rect.width, y: rect.minY + 0.06452 * rect.height))
        bezier4Path.addLine(to: CGPoint(x: rect.minX + 0.06250 * rect.width, y: rect.minY + 0.93548 * rect.height))
        checkmarkColor.setStroke()
        bezier4Path.lineWidth = checkmarkSize * 2
        bezier4Path.stroke()
    }
    
    /// Рисует отметку в форме галочки
    /// - Parameter rect: Вписанная область отметки
    private func tickCheckmark(rect: CGRect) {
        let bezierPath = UIBezierPath()
        bezierPath.move(to: CGPoint(x: rect.minX + 0.04688 * rect.width, y: rect.minY + 0.63548 * rect.height))
        bezierPath.addLine(to: CGPoint(x: rect.minX + 0.34896 * rect.width, y: rect.minY + 0.95161 * rect.height))
        bezierPath.addLine(to: CGPoint(x: rect.minX + 0.95312 * rect.width, y: rect.minY + 0.04839 * rect.height))
        checkmarkColor.setStroke()
        bezierPath.lineWidth = checkmarkSize * 4
        bezierPath.stroke()
    }
    
    // MARK: - Расчёт размеров
    /// Вычисляет центрированную область отметки по текущей доле checkmarkSize
    /// - Parameter rect: Исходная область рисования
    /// - Returns: Прямоугольник внутренней отметки
    private func checkmarkRect(in rect: CGRect) -> CGRect {
        let width = rect.maxX * checkmarkSize
        let height = rect.maxY * checkmarkSize
        let adjustedRect = CGRect(x: (rect.maxX - width) / 2,
                                  y: (rect.maxY - height) / 2,
                                  width: width,
                                  height: height)
        return adjustedRect
    }
    
    // MARK: - Касания
    /// Обрабатывает жест только у доступного контрола
    /// - Parameter recognizer: Распознаватель касания
    @objc private func handleTapGesture(recognizer: UITapGestureRecognizer) {
        guard isEnabled else { return }
        toggleSelection()
    }

    /// Переключает выбор, вызывает callback, отправляет valueChanged и при разрешении даёт тактильный отклик
    private func toggleSelection() {
        isChecked = !isChecked
        valueChanged?(isChecked)
        sendActions(for: .valueChanged)
        
        if useHapticFeedback {
            // Лёгкий тактильный отклик при активации
            feedbackGenerator?.impactOccurred()
            
            // Подготовка генератора к следующему касанию
            feedbackGenerator?.prepare()
        }
    }
    
    /// Проверяет попадание в расширенную область нажатия
    /// - Parameters:
    ///   - point: Точка в локальных координатах контрола
    ///   - event: Системное событие; при расчёте области не используется
    /// - Returns: true, если точка входит в bounds, расширенный на increasedTouchRadius
    override public func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let relativeFrame = self.bounds
        let hitTestEdgeInsets = UIEdgeInsets(top: -increasedTouchRadius, left: -increasedTouchRadius, bottom: -increasedTouchRadius, right: -increasedTouchRadius)
        let hitFrame = relativeFrame.inset(by: hitTestEdgeInsets)
        return hitFrame.contains(point)
    }
    
}
