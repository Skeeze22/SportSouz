//
//  StyledTextField.swift
//  ZdravSouz
//
//  Created by Egor Griva on 25.05.2020.
//  Copyright © 2020 ETICON. All rights reserved.
//

import UIKit

/// Оформляет поле ввода
class StyledTextField: UITextField {
    /// Устанавливает фон, границу, скругление, тень и внутренний отступ исходного поля
    override func awakeFromNib() {
        super.awakeFromNib()
        borderStyle = .none
        backgroundColor = AppTheme.surface
        layer.cornerRadius = AppTheme.radius
        layer.borderWidth = 0.25
        layer.borderColor = AppTheme.border.cgColor
        layer.shadowOpacity = 0.10
        layer.shadowRadius = 3
        layer.shadowOffset = CGSize(width: 0, height: 3)
        layer.shadowColor = UIColor.black.cgColor
        leftView = UIView(frame: CGRect(x: 0, y: 0, width: 20, height: 1))
        leftViewMode = .always
    }

    /// Пересчитывает контур тени под фактический размер поля после Auto Layout
    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }
}
