//
//  PrimaryButton.swift
//  ZdravSouz
//
//  Created by Egor Griva on 26.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Единый доступный элемент, владеющий подписью, состояниями оформления и индикатором загрузки
final class PrimaryButton: UIButton {
    // Индикатор, показываемый вместо подписи во время загрузки.
    private let spinner: UIActivityIndicatorView = {
        let value = UIActivityIndicatorView(frame: .zero)
        if #available(iOS 13.0, *) { value.style = .medium }
        value.color = .white
        return value
    }()
    // Последняя ширина, для которой пересчитана высота многострочной подписи
    private var lastLayoutWidth: CGFloat = 0
    // Показывает индикатор и accessibilityValue загрузки
    var isLoading = false { didSet { updateAppearance(); invalidateIntrinsicContentSize() } }
    // Состояние нажатия
    override var isHighlighted: Bool { didSet { updateAppearance() } }
    // Доступность кнопки
    override var isEnabled: Bool { didSet { updateAppearance() } }
    /// Создаёт кнопку программно и устанавливает общие состояния
    /// - Parameter frame: Начальная геометрия
    override init(frame: CGRect) { super.init(frame: frame); configure() }
    /// Восстанавливает кнопку из storyboard и устанавливает общие состояния
    /// - Parameter coder: Декодер архива UIKit
    required init?(coder: NSCoder) { super.init(coder: coder); configure() }
    /// Настраивает кнопку
    private func configure() {
        if #available(iOS 15.0, *) {
            var style = UIButton.Configuration.plain()
            style.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 24, bottom: 14, trailing: 24)
            style.baseForegroundColor = .white
            style.titleLineBreakMode = .byWordWrapping
            configuration = style
        } else { contentEdgeInsets = UIEdgeInsets(top: 14, left: 24, bottom: 14, right: 24) }
        titleLabel?.font = AppTheme.font(.headline)
        titleLabel?.adjustsFontForContentSizeCategory = true
        titleLabel?.numberOfLines = 0
        titleLabel?.textAlignment = .center
        setTitleColor(.white, for: .normal)
        setTitleColor(.white, for: .disabled)
        layer.cornerRadius = AppTheme.radius
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 2)
        layer.shadowRadius = 3
        addSubview(spinner)
        spinner.isUserInteractionEnabled = false
        spinner.hidesWhenStopped = true
        isAccessibilityElement = true
        titleLabel?.isAccessibilityElement = false
        spinner.isAccessibilityElement = false
        accessibilityTraits = .button
        updateAppearance()
    }
    // Локализует исходную подпись, полученную из storyboard
    override func awakeFromNib() {
        super.awakeFromNib()
        if let title = title(for: .normal) { setTitle(L10n.text(title), for: .normal) }
    }
    // Согласует фон, тень, видимость подписи
    private func updateAppearance() {
        backgroundColor = isLoading ? AppTheme.accent : (!isEnabled ? AppTheme.disabled : (isHighlighted ? AppTheme.pressed : AppTheme.accent))
        layer.shadowOpacity = isEnabled && !isHighlighted ? 0.15 : 0
        titleLabel?.alpha = isLoading ? 0 : 1
        if isLoading { spinner.startAnimating() } else { spinner.stopAnimating() }
        accessibilityValue = isLoading ? L10n.text("Загрузка") : nil
    }
    // Естественная ширина исходной подписи и высота с переносами при доступной ширине
    // Ширина не зависит от уже сжатого bounds, чтобы Auto Layout мог восстановить размер после resize
    override var intrinsicContentSize: CGSize {
        let title = title(for: .normal) ?? ""
        let attributes: [NSAttributedString.Key: Any] = [.font: titleLabel?.font ?? AppTheme.font(.headline)]
        // Ширина описывает исходный текст без переносов. Измерение по текущим bounds
        // возвращало уже сжатую ширину в Auto Layout и не давало кнопке восстановить размер
        let naturalSize = (title as NSString).size(withAttributes: attributes)
        let naturalWidth = ceil(naturalSize.width) + 48
        let width = bounds.width > 0 ? bounds.width : naturalWidth
        let size = (title as NSString).boundingRect(with: CGSize(width: max(1, width - 48), height: .greatestFiniteMagnitude),
                                                  options: .usesLineFragmentOrigin,
                                                  attributes: attributes, context: nil).size
        return CGSize(width: naturalWidth, height: max(AppTheme.minimumHitSize, ceil(size.height) + 28))
    }
    /// Обновляет измерение подписи при изменении ширины, положение индикатора и контур тени
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width != lastLayoutWidth {
            lastLayoutWidth = bounds.width
            titleLabel?.preferredMaxLayoutWidth = max(1, bounds.width - 48)
            invalidateIntrinsicContentSize()
        }
        spinner.center = CGPoint(x: bounds.midX, y: bounds.midY)
        titleLabel?.alpha = isLoading ? 0 : 1
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }
    /// Подбирает шрифт headline в новом окружении и запрашивает повторное измерение
    /// - Parameter previousTraitCollection: Предыдущее окружение UIKit; nil при первоначальной настройке
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        titleLabel?.font = AppTheme.font(.headline, compatibleWith: traitCollection)
        invalidateIntrinsicContentSize()
    }
}

extension UIButton {
    /// Передаёт состояние загрузки в PrimaryButton
    /// - Parameter loading: Нужно ли показать индикатор вместо подписи
    func showLoading(_ loading: Bool) { (self as? PrimaryButton)?.isLoading = loading }
}
