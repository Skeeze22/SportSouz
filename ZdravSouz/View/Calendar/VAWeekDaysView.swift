//
//  VAWeekDaysView.swift
//  ZdravSouz
//
//  Created by Egor Griva on 14.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

public enum VAWeekDaysSymbolsType {
    case short, veryShort
    
    func names(from calendar: Calendar) -> [String] {
        switch self {
        case .short:
            return calendar.shortWeekdaySymbols
        case .veryShort:
            return calendar.veryShortWeekdaySymbols
        }
    }
    
}

public struct VAWeekDaysViewAppearance {
    
    let symbolsType: VAWeekDaysSymbolsType
    let weekDayTextColor: UIColor
    let weekDayTextFont: UIFont
    let leftInset: CGFloat
    let rightInset: CGFloat
    let separatorBackgroundColor: UIColor
    var calendar: Calendar
    
    public init(
        symbolsType: VAWeekDaysSymbolsType = .veryShort,
        weekDayTextColor: UIColor = .black,
        weekDayTextFont: UIFont = UIFont.systemFont(ofSize: 15),
        leftInset: CGFloat = 10.0,
        rightInset: CGFloat = 10.0,
        separatorBackgroundColor: UIColor = .lightGray,
        calendar: Calendar = Calendar.current) {
        self.symbolsType = symbolsType
        self.weekDayTextColor = weekDayTextColor
        self.weekDayTextFont = weekDayTextFont
        self.leftInset = leftInset
        self.rightInset = rightInset
        self.separatorBackgroundColor = separatorBackgroundColor
        self.calendar = calendar
        self.calendar.locale = Locale(identifier: "ru_Ru")
    }
    
}

public class VAWeekDaysView: UIView {
    
    public var appearance = VAWeekDaysViewAppearance() {
        didSet {
            setupView()
        }
    }
    
    private let separatorView = UIView()
    /// Семь подписей в равных колонках Auto Layout, вместо вручную заданных нулевых рамок.
    private var dayLabels = [UILabel]()
    
    override public init(frame: CGRect) {
        super.init(frame: frame)
        
        setupView()
    }
    
    required public init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        
        setupView()
    }
    
    /// Высота текущего шрифта дней недели с отступами; не меньше 32 pt.
    public override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: max(32, (dayLabels.map { $0.font.lineHeight }.max() ?? 0) + 12))
    }

    /// Повторно масштабирует дни недели после изменения окружения.
    ///
    /// - Parameter previousTraitCollection: Предыдущее окружение UIKit; nil при начальной настройке.
    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateFonts()
    }

    /// Масштабирует исходный шрифт caption1 до 20 pt для семиколоночной сетки и обновляет высоту.
    private func updateFonts() {
        let font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: appearance.weekDayTextFont, maximumPointSize: 20, compatibleWith: traitCollection)
        dayLabels.forEach { $0.font = font }
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    /// Пересоздаёт равномерную строку дней недели с разделителем, сохраняя внутренние ограничения Auto Layout.
    private func setupView() {
        subviews.forEach { $0.removeFromSuperview() }
        dayLabels = []
        
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        let names = getWeekdayNames()
        names.forEach { name in
            let label = UILabel()
            label.text = name
            label.textAlignment = .center
            label.font = appearance.weekDayTextFont
            label.adjustsFontForContentSizeCategory = false // Семь колонок используют явно ограниченный шрифт из updateFonts().
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.5
            label.textColor = appearance.weekDayTextColor
            dayLabels.append(label)
            row.addArrangedSubview(label)
        }
        
        separatorView.backgroundColor = appearance.separatorBackgroundColor
        addSubview(row)
        addSubview(separatorView)
        row.translatesAutoresizingMaskIntoConstraints = false
        separatorView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: appearance.leftInset),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -appearance.rightInset),
            row.topAnchor.constraint(equalTo: topAnchor), row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),
            separatorView.leadingAnchor.constraint(equalTo: row.leadingAnchor), separatorView.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            separatorView.bottomAnchor.constraint(equalTo: bottomAnchor), separatorView.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale)
        ])
        updateFonts()
    }
    
    private func getWeekdayNames() -> [String] {
        let symbols = appearance.symbolsType.names(from: appearance.calendar)
        if appearance.calendar.firstWeekday == 1 {
            return symbols
        } else {
            let allDaysWihoutFirst = Array(symbols[appearance.calendar.firstWeekday - 1..<symbols.count])
            return allDaysWihoutFirst + symbols[0..<appearance.calendar.firstWeekday - 1]
        }
    }
    
}
