//
//  VADayView.swift
//  ZdravSouz
//
//  Created by Egor Griva on 12.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

@objc
public protocol VADayViewAppearanceDelegate: class {
    @objc optional func font(for state: VADayState) -> UIFont
    @objc optional func textColor(for state: VADayState) -> UIColor
    @objc optional func textBackgroundColor(for state: VADayState) -> UIColor
    @objc optional func backgroundColor(for state: VADayState) -> UIColor
    @objc optional func borderWidth(for state: VADayState) -> CGFloat
    @objc optional func borderColor(for state: VADayState) -> UIColor
    @objc optional func shape() -> VADayShape
    // percent of the selected area to be painted
    @objc optional func selectedArea() -> CGFloat
}

protocol VADayViewDelegate: class {
    func dayStateChanged(_ day: VADay)
}

class VADayView: UIView {
    
    var day: VADay
    weak var delegate: VADayViewDelegate?
    
    weak var dayViewAppearanceDelegate: VADayViewAppearanceDelegate? {
        return (superview as? VAWeekView)?.dayViewAppearanceDelegate
    }

    /// Подпись числа дня, вписываемая в область выделения с учётом фактической ширины цифр.
    private let dateLabel = UILabel()
    
    init(day: VADay) {
        self.day = day
        super.init(frame: .zero)
        
        self.day.stateChanged = { [weak self] state in
            self?.setState(state)
        }
        
        
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(didTapSelect))
        addGestureRecognizer(tapGesture)
    }
    
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    /// Вписывает подпись в текущую ячейку, задаёт полную доступную дату и обновляет оформление состояния.
    /// Шрифт дополнительно ограничивается геометрией, чтобы двузначные даты не превращались в многоточие.
    func setupDay() {
        let shortestSide: CGFloat = (frame.width < frame.height ? frame.width : frame.height)
        let side: CGFloat = shortestSide * (dayViewAppearanceDelegate?.selectedArea?() ?? 0.8)
        
        let font = dayViewAppearanceDelegate?.font?(for: day.state) ?? dateLabel.font!
        dateLabel.text = VAFormatters.dayFormatter.string(from: day.date)
        // Цифры имеют разную ширину: измерение «31» не гарантирует, что «08» поместится.
        let textSize = ((dateLabel.text ?? "") as NSString).size(withAttributes: [.font: font])
        let scale = min(1, max(1, side - 2) / max(textSize.width, font.lineHeight))
        dateLabel.font = font.withSize(font.pointSize * scale)
        dateLabel.textAlignment = .center
        // Календарь пересоздаёт геометрию при смене размера текста; сохраняем вписанный в круг шрифт.
        dateLabel.adjustsFontForContentSizeCategory = false
        isAccessibilityElement = true
        let fullDate = DateFormatter()
        fullDate.calendar = AppCalendar.current
        fullDate.locale = AppCalendar.current.locale
        fullDate.timeZone = AppCalendar.current.timeZone
        fullDate.dateStyle = .full
        accessibilityLabel = fullDate.string(from: day.date)
        dateLabel.frame = CGRect(
            x: 0,
            y: 0,
            width: side,
            height: side
        )
        dateLabel.center = CGPoint(x: frame.width / 2, y: frame.height / 2)

        setState(day.state)
        addSubview(dateLabel)
    }
    
    /// Сообщает делегату явное нажатие; дни чужого месяца и недоступные дни игнорируются.
    @objc
    private func didTapSelect() {
        guard day.state != .out && day.state != .unavailable else { return }
        delegate?.dayStateChanged(day)
    }
    
    /// Активирует доступный день тем же путём, что и обычное касание.
    ///
    /// - Returns: true, если выбор передан делегату; false для out и unavailable.
    override func accessibilityActivate() -> Bool {
        guard day.state != .out && day.state != .unavailable else { return false }
        didTapSelect()
        return true
    }

    private func setState(_ state: VADayState) {
        accessibilityTraits = state == .selected ? [.button, .selected] : .button
        if state == .out || state == .unavailable { accessibilityTraits.insert(.notEnabled) }
        accessibilityValue = state == .selected ? L10n.text("Есть тренировки") : nil
        if dayViewAppearanceDelegate?.shape?() == .circle && state == .selected {
            dateLabel.clipsToBounds = true
            dateLabel.layer.cornerRadius = dateLabel.frame.height / 2
        }
        
        backgroundColor = dayViewAppearanceDelegate?.backgroundColor?(for: state) ?? backgroundColor
        layer.borderColor = dayViewAppearanceDelegate?.borderColor?(for: state).cgColor ?? layer.borderColor
        layer.borderWidth = dayViewAppearanceDelegate?.borderWidth?(for: state) ?? dateLabel.layer.borderWidth
        
        dateLabel.textColor = dayViewAppearanceDelegate?.textColor?(for: state) ?? dateLabel.textColor
        dateLabel.backgroundColor = dayViewAppearanceDelegate?.textBackgroundColor?(for: state) ?? dateLabel.backgroundColor
        
    }

    
}
