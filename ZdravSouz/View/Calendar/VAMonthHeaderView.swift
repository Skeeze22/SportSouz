//
//  VAMonthHeaderView.swift
//  ZdravSouz
//
//  Created by Egor Griva on 14.06.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

public protocol VAMonthHeaderViewDelegate: class {
    func didTapNextMonth()
    func didTapPreviousMonth()
}

public struct VAMonthHeaderViewAppearance {
    
    let monthFont: UIFont
    let monthTextColor: UIColor
    let monthTextWidth: CGFloat
    let previousButtonImage: UIImage
    let nextButtonImage: UIImage
    let dateFormatter: DateFormatter
    
    static public let defaultFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter
    }()
    
    public init(
        monthFont: UIFont = UIFont.systemFont(ofSize: 21),
        monthTextColor: UIColor = UIColor.black,
        monthTextWidth: CGFloat = 150,
        previousButtonImage: UIImage = UIImage(),
        nextButtonImage: UIImage = UIImage(),
        dateFormatter: DateFormatter = VAMonthHeaderViewAppearance.defaultFormatter) {
        self.monthFont = monthFont
        self.monthTextColor = monthTextColor
        self.monthTextWidth = monthTextWidth
        self.previousButtonImage = previousButtonImage
        self.nextButtonImage = nextButtonImage
        self.dateFormatter = dateFormatter
    }
    
}

public class VAMonthHeaderView: UIView {
    
    public var appearance = VAMonthHeaderViewAppearance() {
        didSet {
            dateFormatter = appearance.dateFormatter
            setupView()
        }
    }
    
    public weak var delegate: VAMonthHeaderViewDelegate?
    
    private var dateFormatter = DateFormatter()
    /// Название месяца и год; высота растёт по фактическим переносам.
    private let monthLabel = UILabel()
    private let previousButton = UIButton()
    private let nextButton = UIButton()
    /// Последняя ширина, при изменении которой нужно повторно измерить многострочный месяц.
    private var lastLayoutWidth: CGFloat = 0
    
    override public init(frame: CGRect) {
        super.init(frame: frame)
        
        setupView()
    }
    
    public required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        
        setupView()
    }
    
    /// Размещает действия шириной 44 pt по краям и переизмеряет заголовок после изменения ширины.
    public override func layoutSubviews() {
        super.layoutSubviews()
        
        if bounds.width != lastLayoutWidth {
            lastLayoutWidth = bounds.width
            invalidateIntrinsicContentSize()
        }
        let buttonWidth: CGFloat = 44
        previousButton.frame = CGRect(x: 0, y: 0, width: buttonWidth, height: bounds.height)
        nextButton.frame = CGRect(x: max(0, bounds.width - buttonWidth), y: 0, width: buttonWidth, height: bounds.height)
        monthLabel.frame = CGRect(x: buttonWidth, y: 0, width: max(0, bounds.width - 2 * buttonWidth), height: bounds.height)
    }

    /// Высота полного названия месяца при доступной ширине между действиями; не меньше 44 pt.
    public override var intrinsicContentSize: CGSize {
        let width = max(1, bounds.width - 88)
        let height = monthLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        return CGSize(width: UIView.noIntrinsicMetric, height: max(44, ceil(height) + 16))
    }

    /// Обновляет headline под окружение экрана и запрашивает повторное измерение.
    ///
    /// - Parameter previousTraitCollection: Предыдущее окружение UIKit; nil при первоначальной настройке.
    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        monthLabel.font = AppTheme.font(.headline, compatibleWith: traitCollection)
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    private func setupView() {
        subviews.forEach{ $0.removeFromSuperview() }
        
        backgroundColor = .white
        monthLabel.font = appearance.monthFont
        monthLabel.adjustsFontForContentSizeCategory = true
        monthLabel.numberOfLines = 0
        previousButton.accessibilityLabel = L10n.text("Предыдущий месяц")
        nextButton.accessibilityLabel = L10n.text("Следующий месяц")
        monthLabel.textAlignment = .center
        monthLabel.textColor = appearance.monthTextColor
        
        previousButton.setImage(appearance.previousButtonImage, for: .normal)
        previousButton.addTarget(self, action: #selector(didTapPrevious(_:)), for: .touchUpInside)
        
        nextButton.setImage(appearance.nextButtonImage, for: .normal)
        nextButton.addTarget(self, action: #selector(didTapNext(_:)), for: .touchUpInside)
        
        addSubview(monthLabel)
        addSubview(previousButton)
        addSubview(nextButton)
        
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }
    
    @objc
    private func didTapNext(_ sender: UIButton) {
        delegate?.didTapNextMonth()
    }
    
    @objc
    private func didTapPrevious(_ sender: UIButton) {
        delegate?.didTapPreviousMonth()
    }
    
}

extension VAMonthHeaderView: VACalendarMonthDelegate {
    
    /// Показывает новый месяц и инвалидирует высоту заголовка.
    ///
    /// - Parameter currentMonth: Дата внутри отображаемого месяца, переданная сеткой.
    public func monthDidChange(_ currentMonth: Date) {
        monthLabel.text = dateFormatter.string(from: currentMonth)
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }
    
}
